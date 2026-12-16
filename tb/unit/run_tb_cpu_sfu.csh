#!/bin/csh -f
# Stall check of one cardinal_cpu running a program set (node 0 files) with NC-Sim.
# Run from the Phase 4 directory after "source setup_v1721.csh":
#   csh -f tb/unit/run_tb_cpu_sfu.csh tests/sfu_hazard
# Files are written to unit_cpu/ (log: unit_cpu/tb_cpu_sfu.log).
set root = $cwd
set prefix = $1
rm -rf unit_cpu
mkdir unit_cpu
cd unit_cpu
cp ../hdl.var .
mkdir work_cpu
echo 'DEFINE work_cpu ./work_cpu' > cds_cpu.lib
set dw = $SYNOPSYS_DC/dw/sim_ver
foreach f (DW_div DW_sqrt DW02_mult DW_div_seq DW_sqrt_seq DW_mult_seq)
    ncvlog -CDSLIB cds_cpu.lib -STATUS -MESSAGES -UPDATE -INCDIR $dw -work work_cpu $dw/$f.v
    if ($status != 0) exit 1
end
ncvlog -CDSLIB cds_cpu.lib -STATUS -MESSAGES -UPDATE -INCDIR ../include -work work_cpu ../design/*.v ../include/imem.v ../include/dmem.v ../tb/unit/tb_cpu_sfu.v
if ($status != 0) exit 1
ncelab -CDSLIB cds_cpu.lib -ACCESS +rwc -NCFATAL INVSUP -ERRORMAX 5 -UPDATE -MESSAGES -TIMESCALE '1ns/10ps' work_cpu.tb_cpu_sfu
if ($status != 0) exit 1
ncsim -CDSLIB cds_cpu.lib -STATUS -NOCOPYRIGHT -MESSAGES -NCFATAL INVSUP -NOWARN DLBRLK -TCL -NOLOG -NOKEY -INPUT ../scripts/runscript_nogui.tcl work_cpu.tb_cpu_sfu +PREFIX=$root/$prefix | tee tb_cpu_sfu.log
