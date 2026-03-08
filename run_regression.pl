use strict;
use warnings;

print "Running simulation...\n";

my $cmd = "vsim -c -do run.do";
system($cmd);

my $exit_code = $? >> 8;   # Extract real exit code

print "\ncode:$exit_code\n";

if ($exit_code == 0) {
    print "Regression Result: PASS\n";
}
elsif ($exit_code == 1) {
    print "Regression Result: FAIL\n";
}
else {
    print "Regression Result: SIMULATION ERROR\n";
}