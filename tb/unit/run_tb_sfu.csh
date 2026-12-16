#!/bin/csh -f
# Unit test of design/sfu.v with NC-Sim.
# Run from the Phase 4 directory after "source setup_v1721.csh":
#   csh -f tb/unit/run_tb_sfu.csh [+VERBOSE]
# Files are written to unit_sim/ (log: unit_sim/tb_sfu.log, waves: unit_sim/tb_sfu.vcd).
rm -rf unit_sim
mkdir unit_sim
cd unit_sim
cp ../hdl.var .
mkdir work_unit
echo 'DEFINE work_unit ./work_unit' > cds_unit.lib
set dw = $SYNOPSYS_DC/dw/sim_ver
foreach f (DW_div DW_sqrt DW02_mult DW_div_seq DW_sqrt_seq DW_mult_seq)
    ncvlog -CDSLIB cds_unit.lib -STATUS -MESSAGES -UPDATE -INCDIR $dw -work work_unit $dw/$f.v
    if ($status != 0) exit 1
end
ncvlog -CDSLIB cds_unit.lib -STATUS -MESSAGES -UPDATE -work work_unit ../design/sfu.v ../tb/unit/sfu_comb_ref.v ../tb/unit/tb_sfu.v
if ($status != 0) exit 1
ncelab -CDSLIB cds_unit.lib -ACCESS +rwc -NCFATAL INVSUP -ERRORMAX 5 -UPDATE -MESSAGES -TIMESCALE '1ns/10ps' work_unit.tb_sfu
if ($status != 0) exit 1
ncsim -CDSLIB cds_unit.lib -STATUS -NOCOPYRIGHT -MESSAGES -NCFATAL INVSUP -NOWARN DLBRLK -TCL -NOLOG -NOKEY -INPUT ../scripts/runscript_nogui.tcl work_unit.tb_sfu $argv | tee tb_sfu.log
