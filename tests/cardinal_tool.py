#!/usr/bin/env python3
# Assembler and ISA reference model for the Cardinal processor (EE577B Phase 2).
# Builds imem/dmem .fill files and the expected data-memory dump from an .asm file.
#
#   python3 tests/cardinal_tool.py asm tests/prog.asm          -> prog_imem.fill, prog_dmem.fill, prog_expected.dump
#   python3 tests/cardinal_tool.py sim imem.fill dmem.fill -o expected.dump
#   python3 tests/cardinal_tool.py dis imem.fill
#   python3 tests/cardinal_tool.py cmp --asm tests/src/<name> -o tests/<name>   (Phase 3, 16 nodes)
#   python3 tests/cardinal_tool.py cmp --fill cmp_test --recv 5:7 --check expected_dmem
# Add --trace to asm/sim to print every executed instruction and register write.
#
# The reference model is written from the ISA and Phase 2 rules only (PPP, division by zero),
# independent of the RTL, so the expected dumps are not copied from the RTL output.

import argparse
import os
import re
import sys

MASK64 = (1 << 64) - 1

OP_ALU, OP_VLD, OP_VSD, OP_VBEZ, OP_VBNEZ, OP_VNOP = 0b101010, 0b100000, 0b100001, 0b100010, 0b100011, 0b111100

# name -> (func code, number of source registers)
ALU_OPS = {
    'vand': (1, 2), 'vor': (2, 2), 'vxor': (3, 2), 'vnot': (4, 1), 'vmov': (5, 1),
    'vadd': (6, 2), 'vsub': (7, 2), 'vmuleu': (8, 2), 'vmulou': (9, 2), 'vsll': (10, 2),
    'vsrl': (11, 2), 'vsra': (12, 2), 'vrtth': (13, 1), 'vdiv': (14, 2), 'vmod': (15, 2),
    'vsqeu': (16, 1), 'vsqou': (17, 1), 'vsqrt': (18, 1),
}
FUNC_NAME = {v[0]: k for k, v in ALU_OPS.items()}
MUL_SQ = ('vmuleu', 'vmulou', 'vsqeu', 'vsqou')

WW_CODE = {'b': 0, 'h': 1, 'w': 2, 'd': 3}
WW_LETTER = 'bhwd'
WW_SIZE = [8, 16, 32, 64]
PPP_CODE = {'a': 0, 'u': 1, 'd': 2, 'e': 3, 'o': 4}
PPP_LETTER = 'audeo'
PPP_BYTE_EN = [0xFF, 0xF0, 0x0F, 0xAA, 0x55]   # bit 7 of the mask = byte 0 (MSB byte)

MEM_OPS = {'vld': OP_VLD, 'vsd': OP_VSD}
BR_OPS = {'vbez': OP_VBEZ, 'vbnez': OP_VBNEZ, 'vbeq': OP_VBEZ, 'vbneq': OP_VBNEZ}


class AsmError(Exception):
    pass


# ---------------------------------------------------------------- subfield helpers

def split(x, size):
    """Split a 64-bit value into subfields, subfield 0 = most significant."""
    n = 64 // size
    m = (1 << size) - 1
    return [(x >> (64 - size * (i + 1))) & m for i in range(n)]


def join(vals, size):
    r = 0
    for v in vals:
        r = (r << size) | (v & ((1 << size) - 1))
    return r


def isqrt(n):
    """Integer floor square root (math.isqrt needs Python 3.8)."""
    if n < 2:
        return n
    x = 1 << ((n.bit_length() + 1) // 2)
    while True:
        y = (x + n // x) // 2
        if y >= x:
            return x
        x = y


# ---------------------------------------------------------------- decode / disassemble

def decode(w):
    """Return a dict describing instruction word w (32-bit int)."""
    op = (w >> 26) & 0x3F
    rd = (w >> 21) & 0x1F
    ra = (w >> 16) & 0x1F
    rb = (w >> 11) & 0x1F
    ppp = (w >> 8) & 0x7
    ww = (w >> 6) & 0x3
    func = w & 0x3F
    imm = w & 0xFFFF
    d = {'word': w, 'op': op, 'rd': rd, 'ra': ra, 'rb': rb, 'ppp': ppp, 'ww': ww,
         'func': func, 'imm': imm, 'kind': 'illegal', 'name': None, 'note': ''}
    if op == OP_ALU:
        name = FUNC_NAME.get(func)
        if name is None:
            d['note'] = 'undefined function code'
        elif ppp > 4:
            d['note'] = 'reserved PPP'
            d['name'] = name
        elif name in MUL_SQ and ww == 3:
            d['note'] = 'WW=d not allowed'
            d['name'] = name
        else:
            d['kind'] = 'alu'
            d['name'] = name
    elif op in (OP_VLD, OP_VSD):
        d['kind'] = 'mem'
        d['name'] = 'vld' if op == OP_VLD else 'vsd'
    elif op in (OP_VBEZ, OP_VBNEZ):
        d['kind'] = 'branch'
        d['name'] = 'vbez' if op == OP_VBEZ else 'vbnez'
    elif op == OP_VNOP:
        d['kind'] = 'nop'
        d['name'] = 'vnop'
    elif w == 0:
        d['kind'] = 'end'
    return d


def disasm(w):
    d = decode(w)
    k = d['kind']
    if k == 'end':
        return 'end'
    if k == 'nop':
        return 'vnop'
    if k == 'mem':
        return '%s r%d, %d' % (d['name'], d['rd'], d['imm'])
    if k == 'branch':
        return '%s r%d, %d' % (d['name'], d['rd'], d['imm'])
    if k == 'alu':
        suffix = WW_LETTER[d['ww']] if d['ppp'] == 0 else PPP_LETTER[d['ppp']] + WW_LETTER[d['ww']]
        nsrc = ALU_OPS[d['name']][1]
        if nsrc == 2:
            return '%s.%s r%d, r%d, r%d' % (d['name'], suffix, d['rd'], d['ra'], d['rb'])
        return '%s.%s r%d, r%d' % (d['name'], suffix, d['rd'], d['ra'])
    if d['name']:
        return 'illegal (%s, %s)' % (d['name'], d['note'])
    return 'illegal (%s)' % (d['note'] or 'undefined opcode')


# ---------------------------------------------------------------- ALU semantics

def alu(name, a, b, ww):
    size = WW_SIZE[ww]
    m = (1 << size) - 1
    A, B = split(a, size), split(b, size)
    if name == 'vand':
        return a & b
    if name == 'vor':
        return a | b
    if name == 'vxor':
        return a ^ b
    if name == 'vnot':
        return ~a & MASK64
    if name == 'vmov':
        return a
    if name == 'vadd':
        return join([x + y for x, y in zip(A, B)], size)
    if name == 'vsub':
        return join([x - y for x, y in zip(A, B)], size)
    if name == 'vsll':
        return join([(x << (y & (size - 1))) & m for x, y in zip(A, B)], size)
    if name == 'vsrl':
        return join([x >> (y & (size - 1)) for x, y in zip(A, B)], size)
    if name == 'vsra':
        out = []
        for x, y in zip(A, B):
            s = y & (size - 1)
            v = x - (1 << size) if (x >> (size - 1)) & 1 else x
            out.append((v >> s) & m)
        return join(out, size)
    if name == 'vrtth':
        h = size // 2
        hm = (1 << h) - 1
        return join([((x & hm) << h) | (x >> h) for x in A], size)
    if name in ('vmuleu', 'vmulou', 'vsqeu', 'vsqou'):
        odd = 1 if name in ('vmulou', 'vsqou') else 0
        src_b = A if name in ('vsqeu', 'vsqou') else B
        return join([A[i + odd] * src_b[i + odd] for i in range(0, len(A), 2)], 2 * size)
    if name == 'vdiv':
        return join([m if y == 0 else x // y for x, y in zip(A, B)], size)
    if name == 'vmod':
        return join([x if y == 0 else x % y for x, y in zip(A, B)], size)
    if name == 'vsqrt':
        return join([isqrt(x) for x in A], size)
    raise ValueError(name)


def merge_bytes(old, new, byte_en):
    """Write the bytes of new selected by byte_en (bit 7 = byte 0) into old."""
    r = old
    for k in range(8):
        if (byte_en >> (7 - k)) & 1:
            sh = 56 - 8 * k
            r = (r & ~(0xFF << sh)) | (new & (0xFF << sh))
    return r & MASK64


# ---------------------------------------------------------------- reference model

def simulate(imem, dmem, max_steps=5000, trace=False, out=sys.stdout):
    """Run the program sequentially (ISA level). Returns (dmem, regs, steps, warnings)."""
    regs = [0] * 32
    mem = list(dmem)
    pc = 0
    steps = 0
    warns = []
    while True:
        idx = (pc >> 2) & 0xFF
        w = imem[idx] if idx < len(imem) else None
        if w is None:
            warns.append('PC %d fetches beyond the program (no end word reached)' % pc)
            break
        d = decode(w)
        if d['kind'] == 'end':
            break
        steps += 1
        if steps > max_steps:
            warns.append('stopped after %d instructions (no end word reached)' % max_steps)
            break
        next_pc = (pc + 4) & 0xFFFFFFFF
        msg = ''
        k = d['kind']
        if k == 'alu':
            res = alu(d['name'], regs[d['ra']], regs[d['rb']], d['ww'])
            if d['rd'] != 0:
                regs[d['rd']] = merge_bytes(regs[d['rd']], res, PPP_BYTE_EN[d['ppp']])
                msg = 'r%d <- %016x' % (d['rd'], regs[d['rd']])
        elif k == 'mem':
            addr = d['imm'] & 0xFF
            if d['name'] == 'vld':
                if d['rd'] != 0:
                    regs[d['rd']] = mem[addr]
                    msg = 'r%d <- mem[%d] = %016x' % (d['rd'], addr, mem[addr])
            else:
                mem[addr] = regs[d['rd']]
                msg = 'mem[%d] <- r%d = %016x' % (addr, d['rd'], mem[addr])
        elif k == 'branch':
            zero = regs[d['rd']] == 0
            taken = zero if d['name'] == 'vbez' else not zero
            if taken:
                next_pc = d['imm']
            msg = 'taken -> PC %d' % d['imm'] if taken else 'not taken'
        elif k == 'illegal':
            msg = 'treated as NOP'
        if trace:
            out.write('PC %4d: %-26s %s\n' % (pc, disasm(w), msg))
        pc = next_pc
    return mem, regs, steps, warns


# ---------------------------------------------------------------- assembler

REG_RE = re.compile(r'^[r$](\d+)$', re.I)


def parse_reg(tok, line_no):
    m = REG_RE.match(tok.strip())
    if not m or int(m.group(1)) > 31:
        raise AsmError('line %d: bad register "%s"' % (line_no, tok))
    return int(m.group(1))


def parse_int(tok, line_no):
    try:
        return int(tok.strip(), 0)
    except ValueError:
        raise AsmError('line %d: bad number "%s"' % (line_no, tok))


def split_mnemonic(mn, line_no):
    """'vadd.eb' / 'VADDeb' / 'vadd.b' -> (base, ppp, ww)."""
    mn = mn.lower()
    if '.' in mn:
        base, suffix = mn.split('.', 1)
    else:
        base, suffix = None, ''
        for name in sorted(list(ALU_OPS) + list(MEM_OPS) + list(BR_OPS) + ['vnop', 'end'],
                           key=len, reverse=True):
            if mn.startswith(name):
                base, suffix = name, mn[len(name):]
                break
        if base is None:
            raise AsmError('line %d: unknown mnemonic "%s"' % (line_no, mn))
    if base not in ALU_OPS:
        if suffix:
            raise AsmError('line %d: "%s" takes no width suffix' % (line_no, mn))
        return base, None, None
    if len(suffix) == 1:
        ppp, ww = 'a', suffix
    elif len(suffix) == 2:
        ppp, ww = suffix[0], suffix[1]
    else:
        raise AsmError('line %d: "%s" needs a WW suffix (b/h/w/d), optionally after a PPP letter (a/u/d/e/o)'
                       % (line_no, mn))
    if ppp not in PPP_CODE or ww not in WW_CODE:
        raise AsmError('line %d: bad PPP/WW suffix in "%s"' % (line_no, mn))
    return base, PPP_CODE[ppp], WW_CODE[ww]


def assemble(text):
    """Return (imem words, dmem words, list of warnings)."""
    lines = []      # (line_no, label_list, mnemonic, operands) or raw
    labels = {}
    dmem = [0] * 256
    pc = 0
    for line_no, raw in enumerate(text.splitlines(), 1):
        code = re.split(r'//|#|;', raw, maxsplit=1)[0].strip()
        if not code:
            continue
        while True:     # labels "name:" at line start
            m = re.match(r'^([A-Za-z_]\w*)\s*:\s*(.*)$', code)
            if not m:
                break
            if m.group(1) in labels:
                raise AsmError('line %d: label "%s" defined twice' % (line_no, m.group(1)))
            labels[m.group(1)] = pc
            code = m.group(2)
        if not code:
            continue
        parts = code.split(None, 1)
        mn = parts[0]
        ops = [o.strip() for o in parts[1].split(',')] if len(parts) > 1 else []
        if mn.lower() == '.data':
            toks = parts[1].split() if len(parts) > 1 else []
            if len(toks) != 2:
                raise AsmError('line %d: use ".data <index> <64-bit hex>"' % line_no)
            idx = parse_int(toks[0], line_no)
            if not 0 <= idx < 256:
                raise AsmError('line %d: data index out of range' % line_no)
            dmem[idx] = int(toks[1], 16) & MASK64
            continue
        lines.append((line_no, mn, ops, pc))
        pc += 4

    words = []
    for line_no, mn, ops, pc in lines:
        if mn.lower() == '.raw':
            if len(ops) != 1:
                raise AsmError('line %d: use ".raw <32-bit hex>"' % line_no)
            words.append(int(ops[0], 16) & 0xFFFFFFFF)
            continue
        base, ppp, ww = split_mnemonic(mn, line_no)
        if base == 'end':
            words.append(0)
        elif base == 'vnop':
            words.append(OP_VNOP << 26)
        elif base in ALU_OPS:
            func, nsrc = ALU_OPS[base]
            if len(ops) != nsrc + 1:
                raise AsmError('line %d: %s needs %d register operands' % (line_no, base, nsrc + 1))
            rd = parse_reg(ops[0], line_no)
            ra = parse_reg(ops[1], line_no)
            rb = parse_reg(ops[2], line_no) if nsrc == 2 else 0
            if base in MUL_SQ and ww == 3:
                raise AsmError('line %d: %s with WW=d is illegal (use .raw to test it)' % (line_no, base))
            words.append((OP_ALU << 26) | (rd << 21) | (ra << 16) | (rb << 11) | (ppp << 8) | (ww << 6) | func)
        else:
            if len(ops) != 2:
                raise AsmError('line %d: %s needs "rD, address"' % (line_no, base))
            rd = parse_reg(ops[0], line_no)
            tgt = ops[1]
            if base in BR_OPS and re.match(r'^[A-Za-z_]\w*$', tgt):
                if tgt not in labels:
                    raise AsmError('line %d: unknown label "%s"' % (line_no, tgt))
                imm = labels[tgt]
            else:
                imm = parse_int(tgt, line_no)
            if not 0 <= imm <= 0xFFFF:
                raise AsmError('line %d: address out of 16-bit range' % line_no)
            op = MEM_OPS.get(base, BR_OPS.get(base))
            words.append((op << 26) | (rd << 21) | imm)
    if len(words) > 256:
        raise AsmError('program has %d instructions (max 256)' % len(words))
    return words, dmem, lint(words)


def lint(words):
    """Check the end-of-program rules the grading programs follow."""
    warns = []
    ends = [i for i, w in enumerate(words) if w == 0]
    if not ends:
        warns.append('no end word (00000000)')
        return warns
    if ends[0] != len(words) - 1:
        warns.append('instructions after the end word would be fetched during the 5 drain cycles')
    e = ends[0]
    if e >= 1 and decode(words[e - 1])['kind'] == 'branch':
        warns.append('end word right after a branch: the testbench stops even if the branch is taken')
    if e < 2 or any(decode(words[e - k])['kind'] != 'nop' for k in (1, 2)):
        warns.append('fewer than two VNOPs before the end word')
    return warns


# ---------------------------------------------------------------- file I/O

def read_fill(path, nbits):
    words = []
    with open(path) as f:
        for raw in f:
            tok = raw.split('//', 1)[0].strip()
            if tok:
                words.append(int(tok, 16) & ((1 << nbits) - 1))
    return words


def write_imem(path, words):
    with open(path, 'w') as f:
        for i, w in enumerate(words):
            f.write('%08X  // %3d (PC %3d): %s\n' % (w, i, 4 * i, disasm(w)))


def write_dmem(path, mem):
    with open(path, 'w') as f:
        for v in mem:
            f.write('%016X\n' % v)


def write_dump(path, mem):
    """Same format as the testbench dump (locations 0-127)."""
    with open(path, 'w') as f:
        for i in range(128):
            f.write('Memory location #%11d : %016x \n' % (i, mem[i]))


def report(steps, warns):
    print('%d instructions executed' % steps)
    for w in warns:
        print('WARNING: ' + w)


# ---------------------------------------------------------------- 16-node CMP reference model (Phase 3)
#
# Sixteen ISA-level processors (the Phase 2 model above), each with a Cardinal NIC
# (one-slot input and output buffer, register map 00/01/10/11) and a simple network:
# every destination has a FIFO of NET_CAPACITY packets in front of its NIC (the two
# VC buffers of its router's PE output port). The model keeps packets from one
# source to one destination in order. The RTL is the final check
# for deadlock: the mesh can also block packets on shared links. Each program set is run
# under several schedules (different relative speeds of the nodes and of the
# network); the final memories must agree, with the received-packet range
# compared as a set. Program errors (load from an empty input buffer, store to a
# full output buffer, self-addressed packet, deadlock) are reported.

NODES = 16
NET_CAPACITY = 2
NIC_IN_BUF, NIC_IN_STATUS, NIC_OUT_BUF, NIC_OUT_STATUS = 0, 1, 2, 3


class CmpError(Exception):
    pass


def packet_dest(p):
    """Destination node of a packet: x = bits 2-3, y = bits 4-5 (bit 0 = MSB)."""
    x = (p >> 60) & 0x3
    y = (p >> 58) & 0x3
    return 4 * y + x


class CmpNode:
    def __init__(self, n, imem, dmem):
        self.n = n
        self.imem = list(imem)
        self.mem = list(dmem) + [0] * (256 - len(dmem))
        self.regs = [0] * 32
        self.pc = 0
        self.done = False
        self.steps = 0
        self.in_buf = 0
        self.in_full = False
        self.out_buf = 0
        self.out_full = False
        self.sent = 0
        self.received = 0

    def step(self):
        """Execute one instruction. Raises CmpError on a program error."""
        idx = (self.pc >> 2) & 0xFF
        w = self.imem[idx] if idx < len(self.imem) else None
        if w is None:
            raise CmpError('node %d: PC %d fetches beyond the program' % (self.n, self.pc))
        d = decode(w)
        if d['kind'] == 'end':
            self.done = True
            return
        self.steps += 1
        next_pc = (self.pc + 4) & 0xFFFFFFFF
        k = d['kind']
        if k == 'alu':
            res = alu(d['name'], self.regs[d['ra']], self.regs[d['rb']], d['ww'])
            if d['rd'] != 0:
                self.regs[d['rd']] = merge_bytes(self.regs[d['rd']], res, PPP_BYTE_EN[d['ppp']])
        elif k == 'mem':
            imm = d['imm']
            if (imm >> 14) == 0x3:          # addr_out[16:17] = 11: NIC register imm[14:15]
                reg = imm & 0x3
                if d['name'] == 'vld':
                    value = self.nic_load(reg)
                    if d['rd'] != 0:
                        self.regs[d['rd']] = value
                else:
                    self.nic_store(reg, self.regs[d['rd']])
            else:
                addr = imm & 0xFF
                if d['name'] == 'vld':
                    if d['rd'] != 0:
                        self.regs[d['rd']] = self.mem[addr]
                else:
                    self.mem[addr] = self.regs[d['rd']]
        elif k == 'branch':
            zero = self.regs[d['rd']] == 0
            taken = zero if d['name'] == 'vbez' else not zero
            if taken:
                next_pc = d['imm']
        self.pc = next_pc

    def nic_load(self, reg):
        if reg == NIC_IN_BUF:
            if not self.in_full:
                raise CmpError('node %d PC %d: load from the empty input buffer' % (self.n, self.pc))
            self.in_full = False
            self.received += 1
            return self.in_buf
        if reg == NIC_IN_STATUS:
            return 1 if self.in_full else 0
        if reg == NIC_OUT_STATUS:
            return 1 if self.out_full else 0
        return 0                            # output buffer is write only

    def nic_store(self, reg, value):
        if reg != NIC_OUT_BUF:
            return                          # read-only registers: ignored
        if self.out_full:
            raise CmpError('node %d PC %d: store to the full output buffer (the packet would be lost)'
                           % (self.n, self.pc))
        if packet_dest(value) == self.n:
            raise CmpError('node %d PC %d: packet %016x is addressed to the node itself'
                           % (self.n, self.pc, value))
        self.out_buf = value
        self.out_full = True
        self.sent += 1


def cmp_run(imems, dmems, schedule, max_steps=20000, capacity=NET_CAPACITY):
    """Run the 16 nodes under one schedule. schedule = None (round robin) or a random.Random."""
    nodes = [CmpNode(n, imems[n], dmems[n]) for n in range(NODES)]
    queue = [[] for _ in range(NODES)]      # packets in the network, per destination
    order = list(range(NODES))
    while not all(nd.done for nd in nodes):
        if schedule is not None:
            schedule.shuffle(order)
        for n in order:
            nd = nodes[n]
            burst = 1 if schedule is None else schedule.randint(0, 3)
            for _ in range(burst):
                if not nd.done:
                    nd.step()
            if nd.steps > max_steps:
                stuck = [m.n for m in nodes if not m.done]
                raise CmpError('nodes %s did not finish within %d instructions (deadlock?)' % (stuck, max_steps))
        # network: output buffer -> destination FIFO -> destination input buffer
        for n in order:
            src = nodes[n]
            if src.out_full and (schedule is None or schedule.random() < 0.6):
                q = queue[packet_dest(src.out_buf)]
                if len(q) < capacity:
                    q.append(src.out_buf)
                    src.out_full = False
        for n in order:
            dst = nodes[n]
            if queue[n] and not dst.in_full and (schedule is None or schedule.random() < 0.6):
                dst.in_buf = queue[n].pop(0)
                dst.in_full = True
    for nd in nodes:
        if queue[nd.n]:
            raise CmpError('node %d finished with %d packet(s) still addressed to it' % (nd.n, len(queue[nd.n])))
        if nd.out_full or nd.in_full:
            raise CmpError('node %d finished with a packet still in its NIC (%s buffer)'
                           % (nd.n, 'output' if nd.out_full else 'input'))
    return nodes


def mask_hop(value):
    """The hop field (bits 8-15) of a received packet is not compared: write it as xx."""
    s = '%016x' % value
    return s[:2] + 'xx' + s[4:]


def cmp_compare(a, b, lo, hi):
    """True if two runs agree: exact outside [lo, hi], as a multiset of masked values inside."""
    for n in range(NODES):
        for i in range(256):
            if not lo <= i <= hi and a[n].mem[i] != b[n].mem[i]:
                return False
        if lo <= hi:
            sa = sorted(mask_hop(v) for v in a[n].mem[lo:hi + 1])
            sb = sorted(mask_hop(v) for v in b[n].mem[lo:hi + 1])
            if sa != sb:
                return False
    return True


def write_cmp_dump(path, mem, lo, hi):
    """Expected dump (locations 0-127); the hop field of the received range is xx."""
    with open(path, 'w') as f:
        for i in range(128):
            value = mask_hop(mem[i]) if lo <= i <= hi else '%016x' % mem[i]
            f.write('Memory location #%11d : %s \n' % (i, value))


def cmp_load_asm(src_dir):
    """Assemble <src_dir>/node_N.asm (N = 0..15). '.recv lo hi' gives the received range."""
    imems, dmems, ranges = [], [], set()
    for n in range(NODES):
        path = os.path.join(src_dir, 'node_%d.asm' % n)
        with open(path) as f:
            text = f.read()
        kept = []
        for line in text.splitlines():
            toks = line.split()
            if toks and toks[0] == '.recv':
                ranges.add((int(toks[1]), int(toks[2])))
                kept.append('')
            else:
                kept.append(line)
        try:
            words, dmem, _ = assemble('\n'.join(kept))
        except AsmError as e:
            raise AsmError('%s: %s' % (path, e))
        imems.append(words)
        dmems.append(dmem)
    if len(ranges) > 1:
        raise CmpError('the nodes declare different .recv ranges: %s' % sorted(ranges))
    lo, hi = ranges.pop() if ranges else (0, -1)
    return imems, dmems, lo, hi


def cmp_main(args):
    import random
    if args.asm:
        imems, dmems, lo, hi = cmp_load_asm(args.asm)
    else:
        imems = [read_fill('%s.imem.%d.fill' % (args.fill, n), 32) for n in range(NODES)]
        dmems = [read_fill('%s.dmem.%d.fill' % (args.fill, n), 64) for n in range(NODES)]
        lo, hi = (0, -1)
    if args.recv:
        lo, hi = [int(x) for x in args.recv.split(':')]
    ref = cmp_run(imems, dmems, None)
    for seed in range(args.schedules):
        other = cmp_run(imems, dmems, random.Random(seed))
        if not cmp_compare(ref, other, lo, hi):
            raise CmpError('schedule %d gives different memories: the result depends on timing' % seed)
    if args.asm and args.out:
        for n in range(NODES):
            write_imem('%s.imem.%d.fill' % (args.out, n), imems[n])
            write_dmem('%s.dmem.%d.fill' % (args.out, n), dmems[n])
    if args.out:
        for n in range(NODES):
            write_cmp_dump('%s_exp.%d.dump' % (args.out, n), ref[n].mem, lo, hi)
    steps = max(nd.steps for nd in ref)
    print('16 nodes finished; %d schedules agree; most instructions on one node: %d; packets: %d'
          % (args.schedules + 1, steps, sum(nd.sent for nd in ref)))
    if lo <= hi and args.out:
        print('received range %d:%d  ->  make test PREFIX=%s EXPECTED=%s_exp UNORDERED=%d:%d'
              % (lo, hi, args.out, args.out, lo, hi))
    if steps > 8000:
        print('WARNING: %d instructions on one node may exceed the 20000-cycle limit of the testbench' % steps)
    return ref, lo, hi


def cmp_check(ref, prefix, lo, hi):
    """Compare the model with existing expected dumps <prefix>.N.dump, as the testbench does."""
    bad = 0
    for n in range(NODES):
        exp = {}
        with open('%s.%d.dump' % (prefix, n)) as f:
            for line in f:
                m = re.match(r'Memory location #\s*(\d+)\s*:\s*([0-9a-fA-Fx]+)', line)
                if m:
                    exp[int(m.group(1))] = m.group(2).lower()
        got = {i: '%016x' % ref[n].mem[i] for i in exp}
        for i in exp:
            if lo <= i <= hi:
                continue
            if any(e != 'x' and e != g for e, g in zip(exp[i], got[i])):
                print('node %d MEM[%d]: model %s, expected %s' % (n, i, got[i], exp[i]))
                bad += 1
        if lo <= hi:
            if sorted(mask_hop(ref[n].mem[i]) for i in range(lo, hi + 1)) != sorted(exp[i] for i in range(lo, hi + 1)):
                print('node %d MEM[%d:%d]: model %s, expected %s' % (n, lo, hi,
                      [mask_hop(ref[n].mem[i]) for i in range(lo, hi + 1)], [exp[i] for i in range(lo, hi + 1)]))
                bad += 1
    print('model vs %s.N.dump: %s' % (prefix, 'all match' if bad == 0 else '%d mismatches' % bad))
    return bad == 0


def main():
    p = argparse.ArgumentParser(description='Cardinal assembler and reference model')
    sub = p.add_subparsers(dest='cmd')
    pa = sub.add_parser('asm', help='assemble an .asm file and generate the expected dump')
    pa.add_argument('src')
    pa.add_argument('-o', '--out', help='output prefix (default: source path without .asm)')
    pa.add_argument('--trace', action='store_true')
    ps = sub.add_parser('sim', help='run existing .fill files through the reference model')
    ps.add_argument('imem')
    ps.add_argument('dmem')
    ps.add_argument('-o', '--out', default='expected.dump')
    ps.add_argument('--trace', action='store_true')
    pd = sub.add_parser('dis', help='disassemble an imem .fill file')
    pd.add_argument('imem')
    pc = sub.add_parser('cmp', help='16-node CMP model: expected dumps of a Phase 3 program set')
    src = pc.add_mutually_exclusive_group(required=True)
    src.add_argument('--asm', help='directory with node_0.asm ... node_15.asm')
    src.add_argument('--fill', help='prefix of existing <prefix>.imem.N.fill / .dmem.N.fill')
    pc.add_argument('-o', '--out', help='output prefix: <out>.imem/dmem.N.fill and <out>_exp.N.dump')
    pc.add_argument('--recv', help='received-packet range lo:hi (default: the .recv line)')
    pc.add_argument('--schedules', type=int, default=20, help='random schedules that must agree')
    pc.add_argument('--check', help='also compare with existing expected dumps <prefix>.N.dump')
    args = p.parse_args()

    try:
        if args.cmd == 'asm':
            with open(args.src) as f:
                words, dmem, warns = assemble(f.read())
            prefix = args.out or os.path.splitext(args.src)[0]
            mem, regs, steps, swarns = simulate(words, dmem, trace=args.trace)
            write_imem(prefix + '_imem.fill', words)
            write_dmem(prefix + '_dmem.fill', dmem)
            write_dump(prefix + '_expected.dump', mem)
            print('wrote %s_imem.fill, %s_dmem.fill, %s_expected.dump' % (prefix, prefix, prefix))
            report(steps, warns + swarns)
        elif args.cmd == 'sim':
            words = read_fill(args.imem, 32)
            dmem = read_fill(args.dmem, 64)
            dmem += [0] * (256 - len(dmem))
            mem, regs, steps, swarns = simulate(words, dmem, trace=args.trace)
            write_dump(args.out, mem)
            print('wrote ' + args.out)
            report(steps, lint(words) + swarns)
        elif args.cmd == 'cmp':
            ref, lo, hi = cmp_main(args)
            if args.check and not cmp_check(ref, args.check, lo, hi):
                sys.exit(1)
        elif args.cmd == 'dis':
            for i, w in enumerate(read_fill(args.imem, 32)):
                print('%08X  // %3d (PC %3d): %s' % (w, i, 4 * i, disasm(w)))
        else:
            p.print_help()
    except AsmError as e:
        print('ERROR: %s' % e)
        sys.exit(1)
    except CmpError as e:
        print('ERROR: %s' % e)
        sys.exit(1)


if __name__ == '__main__':
    main()
