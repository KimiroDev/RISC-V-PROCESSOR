
my $argc = @ARGV;
if ($argc != 2) {
    print "\nUsage: perl .\\rvc.pl <riscv assembly file> <output .mem file>\n\n";
    exit;
}
open(PROGRAM_FILE, "<$ARGV[0]") or die "Couldn't open $ARGV[0] ($!).\n";
open(OUTPUT_FILE, ">$ARGV[1]") or die "Couldn't generate $ARGV[1] ($!).\n";

my $asm_file_line = 0;
my $bin_instr_count = 0;
my %labels = {};

while (<PROGRAM_FILE>) {
    #print "hi\n"; 

    print "$_";

    $asm_file_line += 1;

    ($instr, $rest) = split /\s+/, $_, 2;
    my $instr_bin = 0;

    if ($instr eq 'addi') {
        ($rd, $rs, $imm) = $rest =~ m/x(\d+),?\s*x(\d+),?\s*(-?\d+)/;

        my $opcode  = 0b0010011;
        my $funct3  = 0b000;
        
        $imm = $imm & 0xFFF;
        # print $imm, "\n";

        $instr_bin = 
             ($imm << 20)
            |($rs << 15)
            |($funct3 << 12)
            |($rd << 7)
            |($opcode);

        #printf OUTPUT_FILE "%032b\n", $instr_bin;

        $bin_instr_count += 1;
    }

    elsif ($instr eq 'lw')  # bug 1: use 'eq' for string comparison, not ==
{
    ($rd, $imm, $rs) = $rest =~ m/x(\d+),\s*(-?\d+)\(x(\d+)\)/;  # bug 2: $rest not rest

        my $opcode = 0b0000011;
        my $funct3 = 0b010;

        $imm = $imm & 0xFFF;

        $instr_bin =
            ($imm    << 20)
            |($rs     << 15)
            |($funct3 << 12)
            |($rd     << 7)
            |($opcode);

        $bin_instr_count += 1;
    }

    my $b0 = $instr_bin & 0xFF;
    my $b1 = ($instr_bin >>  8) & 0xFF;
    my $b2 = ($instr_bin >> 16) & 0xFF;
    my $b3 = ($instr_bin >> 24) & 0xFF;

    #print "$b0\n";
    #print "$b1\n";
    #print "$b2\n";
    #print "$b3\n";

    printf OUTPUT_FILE "%08b\n", $b0;
    printf OUTPUT_FILE "%08b\n", $b1;
    printf OUTPUT_FILE "%08b\n", $b2;
    printf OUTPUT_FILE "%08b\n", $b3;

    print "$instr\n\n";
}

#instructions are 4 bytes long
#+1 bc of how ranges work in perl
for $i (0 .. (4092 - $bin_instr_count * 4) + 1) {
    print OUTPUT_FILE "00000000\n";
}

close PROGRAM_FILE