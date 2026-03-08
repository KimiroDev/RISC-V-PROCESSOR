use strict;
use warnings;

my $argc = @ARGV;
unless ($argc == 1) {
    print "\n\nUsage: perl .\\run_waveform.pl <mem file for initial program>\n\n";
    exit;
}

print "Building simulation script...\n";

#old
#my $cmd = "vsim -do run_waveform.do";
#system($cmd);

open my $fh, '<', 'sources.txt' or die "Cannot open sources.txt: $!";
my @folders;
while (my $line = <$fh>) {
    chomp $line;
    next if $line =~ /^\s*$/; # skip empty lines?!?
    push @folders, $line;
}
close $fh;

my $vlog_cmd = "vlog -sv";

foreach my $dir (@folders) {
    $vlog_cmd .= " $dir";
}

my $vsim_cmd = "vsim top +MEMFILE=$ARGV[0]";

my $wave_do = << 'END_DO';

add wave /top/clk
add wave /top/reset

add wave -group control -position end sim:/top/dut_/Control/*
add wave -group alu -position end sim:top/dut_/ALU/*
add wave -group dut_signals -position end sim:top/dut_/*
add wave -group reg_bank -position end sim:top/dut_/Register_bank/*
add wave -group reg_bank -position end sim:top/dut_/Register_bank/registers

run -all

wave zoom full
END_DO

open my $do_fh, '>', 'run_waveform.do' or die $!;
print $do_fh "vdel -all\n";
print $do_fh "vlib work\n";
print $do_fh "vmap work work\n";
print $do_fh "$vlog_cmd\n";
print $do_fh "$vsim_cmd\n";
print $do_fh "$wave_do\n";
close $do_fh;

print "Script built successfully (run_waveform.do).\n";
print "Running simulation...\n";

system("vsim -do run_waveform.do");
print "Done."