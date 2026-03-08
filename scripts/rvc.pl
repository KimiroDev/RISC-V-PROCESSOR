#!/usr/bin/perl
use strict;
use warnings;

my $argc = @ARGV;
if ($argc != 2) {
    print "\nUsage: perl rvc.pl <riscv assembly file> <output .mem file>\n\n";
    exit;
}

open(PROGRAM_FILE, "<$ARGV[0]") or die "Couldn't open $ARGV[0] ($!).\n";
open(OUTPUT_FILE,  ">$ARGV[1]") or die "Couldn't generate $ARGV[1] ($!).\n";

my @lines  = ();
my %labels = ();

# -----------------------------------------------------------------------
# PASS 1 — strip comments/blanks, expand pseudo sizes, record labels
# -----------------------------------------------------------------------
my $word_count = 0;

while (<PROGRAM_FILE>) {
    chomp;
    s/#.*$//;        # strip comments
    s/^\s+|\s+$//g;  # trim whitespace
    next if /^$/;    # skip blank lines

    if (/^(\w+):\s*(.*)$/) {
        my ($label, $remainder) = ($1, $2);
        $labels{$label} = $word_count * 4;
        $remainder =~ s/^\s+|\s+$//g;
        next if $remainder eq '';
        $_ = $remainder;
    }

    my ($instr) = split /\s+/, $_, 2;
    $instr = lc($instr);

    my $size = instr_size($instr, $_);
    push @lines, { line => $_, addr => $word_count * 4, size => $size };
    $word_count += $size;
}
close PROGRAM_FILE;

for my $entry (@lines) {
    printf "0x%03x: %s\n", $entry->{addr}, $entry->{line};
}

# -----------------------------------------------------------------------
# PASS 2 — assemble
# -----------------------------------------------------------------------
my @words = ();

for my $entry (@lines) {
    my $line = $entry->{line};
    my $pc   = $entry->{addr};

    my ($instr, $rest) = split /\s+/, $line, 2;
    $rest  //= '';
    $instr   = lc($instr);

    my @result = assemble($instr, $rest, $pc, \%labels);
    die "Unknown or malformed instruction '$instr' at PC $pc: $line\n" unless @result;
    push @words, @result;
}

# -----------------------------------------------------------------------
# OUTPUT — little-endian, one byte per line in binary
# -----------------------------------------------------------------------
for my $word (@words) {
    printf OUTPUT_FILE "%08b\n",  ($word        & 0xFF);
    printf OUTPUT_FILE "%08b\n", (($word >>  8) & 0xFF);
    printf OUTPUT_FILE "%08b\n", (($word >> 16) & 0xFF);
    printf OUTPUT_FILE "%08b\n", (($word >> 24) & 0xFF);
}

# pad to 4096 bytes
my $used = scalar(@words) * 4;
for (1 .. (4096 - $used)) {
    print OUTPUT_FILE "00000000\n";
}

close OUTPUT_FILE;
printf "Assembled %d instruction words (%d bytes).\n", scalar(@words), scalar(@words) * 4;

# =======================================================================
# instr_size — how many 32-bit words does this mnemonic emit?
# =======================================================================
sub instr_size {
    my ($instr, $line) = @_;
    if ($instr eq 'li') {
        if ($line =~ m/x\d+,\s*(-?\d+)/) {
            my $v = int($1);
            return 1 if ($v >= -2048 && $v <= 2047);
        }
        return 2;
    }
    return 2 if $instr eq 'la';
    return 2 if $instr eq 'call';
    return 2 if $instr eq 'tail';
    return 1;
}

# =======================================================================
# sign_extend
# =======================================================================
sub sign_extend {
    my ($val, $bits) = @_;
    my $sign_bit = 1 << ($bits - 1);
    return ($val & ($sign_bit - 1)) - ($val & $sign_bit ? $sign_bit : 0);
}

# =======================================================================
# resolve_offset — label or literal integer -> byte offset from pc
# =======================================================================
sub resolve_offset {
    my ($target, $pc, $labels) = @_;
    return int($target) if $target =~ /^-?\d+$/;
    die "Undefined label '$target'\n" unless exists $labels->{$target};
    return $labels->{$target} - $pc;
}

# =======================================================================
# encode_branch
# =======================================================================
sub encode_branch {
    my ($funct3, $rs1, $rs2, $offset) = @_;
    $offset = $offset & 0x1FFF;
    my $imm12  = ($offset >> 12) & 0x1;
    my $imm11  = ($offset >> 11) & 0x1;
    my $imm105 = ($offset >>  5) & 0x3F;
    my $imm41  = ($offset >>  1) & 0xF;
    return ( ($imm12  << 31) | ($imm105 << 25) | ($rs2 << 20) | ($rs1 << 15)
           | ($funct3 << 12) | ($imm41  <<  8) | ($imm11 << 7) | 0b1100011 );
}

# =======================================================================
# encode_jal
# =======================================================================
sub encode_jal {
    my ($rd, $offset) = @_;
    $offset = $offset & 0x1FFFFF;
    my $imm20   = ($offset >> 20) & 0x1;
    my $imm1912 = ($offset >> 12) & 0xFF;
    my $imm11   = ($offset >> 11) & 0x1;
    my $imm101  = ($offset >>  1) & 0x3FF;
    return ( ($imm20   << 31) | ($imm101  << 21) | ($imm11 << 20)
           | ($imm1912 << 12) | ($rd << 7) | 0b1101111 );
}

# =======================================================================
# assemble — returns list of 32-bit words
# =======================================================================
sub assemble {
    my ($instr, $rest, $pc, $labels) = @_;

    # -------------------------------------------------------------------
    # R-TYPE
    # -------------------------------------------------------------------
    my %r_type = (
        add  => { funct3 => 0b000, funct7 => 0b0000000 },
        sub  => { funct3 => 0b000, funct7 => 0b0100000 },
        sll  => { funct3 => 0b001, funct7 => 0b0000000 },
        slt  => { funct3 => 0b010, funct7 => 0b0000000 },
        sltu => { funct3 => 0b011, funct7 => 0b0000000 },
        xor  => { funct3 => 0b100, funct7 => 0b0000000 },
        srl  => { funct3 => 0b101, funct7 => 0b0000000 },
        sra  => { funct3 => 0b101, funct7 => 0b0100000 },
        or   => { funct3 => 0b110, funct7 => 0b0000000 },
        and  => { funct3 => 0b111, funct7 => 0b0000000 },
    );

    if (exists $r_type{$instr}) {
        my ($rd, $rs1, $rs2) = $rest =~ m/x(\d+),\s*x(\d+),\s*x(\d+)/;
        die "Bad R-type syntax: $rest\n" unless defined $rd;
        my $f = $r_type{$instr};
        return ( ($f->{funct7} << 25) | ($rs2 << 20) | ($rs1 << 15)
               | ($f->{funct3} << 12) | ($rd  <<  7) | 0b0110011 );
    }

    # -------------------------------------------------------------------
    # I-TYPE ALU
    # -------------------------------------------------------------------
    my %i_alu = (
        addi  => 0b000,
        slti  => 0b010,
        sltiu => 0b011,
        xori  => 0b100,
        ori   => 0b110,
        andi  => 0b111,
    );

    if (exists $i_alu{$instr}) {
        my ($rd, $rs1, $imm) = $rest =~ m/x(\d+),\s*x(\d+),\s*(-?\d+)/;
        die "Bad I-type ALU syntax: $rest\n" unless defined $rd;
        $imm = int($imm) & 0xFFF;
        return ( ($imm << 20) | ($rs1 << 15) | ($i_alu{$instr} << 12)
               | ($rd  <<  7) | 0b0010011 );
    }

    # shifts
    if ($instr eq 'slli') {
        my ($rd, $rs1, $shamt) = $rest =~ m/x(\d+),\s*x(\d+),\s*(\d+)/;
        die "Bad slli syntax: $rest\n" unless defined $rd;
        return ( ($shamt & 0x1F) << 20 | ($rs1 << 15) | (0b001 << 12)
               | ($rd << 7) | 0b0010011 );
    }
    if ($instr eq 'srli') {
        my ($rd, $rs1, $shamt) = $rest =~ m/x(\d+),\s*x(\d+),\s*(\d+)/;
        die "Bad srli syntax: $rest\n" unless defined $rd;
        return ( ($shamt & 0x1F) << 20 | ($rs1 << 15) | (0b101 << 12)
               | ($rd << 7) | 0b0010011 );
    }
    if ($instr eq 'srai') {
        my ($rd, $rs1, $shamt) = $rest =~ m/x(\d+),\s*x(\d+),\s*(\d+)/;
        die "Bad srai syntax: $rest\n" unless defined $rd;
        return ( (0b0100000 << 25) | (($shamt & 0x1F) << 20) | ($rs1 << 15)
               | (0b101 << 12) | ($rd << 7) | 0b0010011 );
    }

    # -------------------------------------------------------------------
    # LOADS
    # -------------------------------------------------------------------
    my %loads = (
        lb  => 0b000,
        lh  => 0b001,
        lw  => 0b010,
        lbu => 0b100,
        lhu => 0b101,
    );

    if (exists $loads{$instr}) {
        my ($rd, $imm, $rs1) = $rest =~ m/x(\d+),\s*(-?\d+)\(x(\d+)\)/;
        die "Bad load syntax: $rest\n" unless defined $rd;
        $imm = int($imm) & 0xFFF;
        return ( ($imm << 20) | ($rs1 << 15) | ($loads{$instr} << 12)
               | ($rd  <<  7) | 0b0000011 );
    }

    # -------------------------------------------------------------------
    # STORES
    # -------------------------------------------------------------------
    my %stores = (
        sb => 0b000,
        sh => 0b001,
        sw => 0b010,
    );

    if (exists $stores{$instr}) {
        my ($rs2, $imm, $rs1) = $rest =~ m/x(\d+),\s*(-?\d+)\(x(\d+)\)/;
        die "Bad store syntax: $rest\n" unless defined $rs2;
        $imm = int($imm) & 0xFFF;
        my $imm_hi = ($imm >> 5) & 0x7F;
        my $imm_lo =  $imm       & 0x1F;
        return ( ($imm_hi << 25) | ($rs2 << 20) | ($rs1 << 15)
               | ($stores{$instr} << 12) | ($imm_lo << 7) | 0b0100011 );
    }

    # -------------------------------------------------------------------
    # BRANCHES
    # -------------------------------------------------------------------
    my %branches = (
        beq  => 0b000,
        bne  => 0b001,
        blt  => 0b100,
        bge  => 0b101,
        bltu => 0b110,
        bgeu => 0b111,
    );

    if (exists $branches{$instr}) {
        my ($rs1, $rs2, $target) = $rest =~ m/x(\d+),\s*x(\d+),\s*(\S+)/;
        die "Bad branch syntax: $rest\n" unless defined $rs1;
        my $offset = resolve_offset($target, $pc, $labels);
        return encode_branch($branches{$instr}, $rs1, $rs2, $offset);
    }

    # -------------------------------------------------------------------
    # JAL / JALR
    # -------------------------------------------------------------------
    if ($instr eq 'jal') {
        my ($rd, $target);
        if    ($rest =~ m/^x(\d+),\s*(\S+)$/) { ($rd, $target) = ($1, $2); }
        elsif ($rest =~ m/^(\S+)$/)            { ($rd, $target) = (1,  $1); }
        else  { die "Bad jal syntax: $rest\n"; }
        my $offset = resolve_offset($target, $pc, $labels);
        return encode_jal($rd, $offset);
    }

    if ($instr eq 'jalr') {
        my ($rd, $rs1, $imm);
        if    ($rest =~ m/^x(\d+),\s*x(\d+),\s*(-?\d+)$/) { ($rd, $rs1, $imm) = ($1, $2, $3); }
        elsif ($rest =~ m/^x(\d+)$/)                       { ($rd, $rs1, $imm) = (1,  $1,  0); }
        else  { die "Bad jalr syntax: $rest\n"; }
        $imm = int($imm) & 0xFFF;
        return ( ($imm << 20) | ($rs1 << 15) | ($rd << 7) | 0b1100111 );
    }

    # -------------------------------------------------------------------
    # LUI / AUIPC
    # -------------------------------------------------------------------
    if ($instr eq 'lui') {
        my ($rd, $imm) = $rest =~ m/x(\d+),\s*(-?\d+)/;
        die "Bad lui syntax: $rest\n" unless defined $rd;
        return ( (int($imm) & 0xFFFFF) << 12 | ($rd << 7) | 0b0110111 );
    }

    if ($instr eq 'auipc') {
        my ($rd, $imm) = $rest =~ m/x(\d+),\s*(-?\d+)/;
        die "Bad auipc syntax: $rest\n" unless defined $rd;
        return ( (int($imm) & 0xFFFFF) << 12 | ($rd << 7) | 0b0010111 );
    }

    # -------------------------------------------------------------------
    # PSEUDOINSTRUCTIONS
    # -------------------------------------------------------------------

    if ($instr eq 'nop') {
        return assemble('addi', 'x0, x0, 0', $pc, $labels);
    }

    if ($instr eq 'mv') {
        my ($rd, $rs) = $rest =~ m/x(\d+),\s*x(\d+)/;
        die "Bad mv syntax: $rest\n" unless defined $rd;
        return assemble('addi', "x$rd, x$rs, 0", $pc, $labels);
    }

    if ($instr eq 'li') {
        my ($rd, $imm) = $rest =~ m/x(\d+),\s*(-?\d+)/;
        die "Bad li syntax: $rest\n" unless defined $rd;
        my $v = int($imm);
        if ($v >= -2048 && $v <= 2047) {
            return assemble('addi', "x$rd, x0, $v", $pc, $labels);
        }
        my $lo        = $v & 0xFFF;
        my $lo_signed = sign_extend($lo, 12);
        my $hi        = ($v - $lo_signed) >> 12;
        my $w1 = assemble('lui',  "x$rd, $hi",              $pc,     $labels);
        my $w2 = assemble('addi', "x$rd, x$rd, $lo_signed", $pc + 4, $labels);
        return ($w1, $w2);
    }

    if ($instr eq 'la') {
        my ($rd, $target) = $rest =~ m/x(\d+),\s*(\S+)/;
        die "Bad la syntax: $rest\n" unless defined $rd;
        my $offset    = resolve_offset($target, $pc, $labels);
        my $lo        = $offset & 0xFFF;
        my $lo_signed = sign_extend($lo, 12);
        my $hi        = ($offset - $lo_signed) >> 12;
        my $w1 = assemble('auipc', "x$rd, $hi",              $pc,     $labels);
        my $w2 = assemble('addi',  "x$rd, x$rd, $lo_signed", $pc + 4, $labels);
        return ($w1, $w2);
    }

    if ($instr eq 'not') {
        my ($rd, $rs) = $rest =~ m/x(\d+),\s*x(\d+)/;
        die "Bad not syntax: $rest\n" unless defined $rd;
        return assemble('xori', "x$rd, x$rs, -1", $pc, $labels);
    }

    if ($instr eq 'neg') {
        my ($rd, $rs) = $rest =~ m/x(\d+),\s*x(\d+)/;
        die "Bad neg syntax: $rest\n" unless defined $rd;
        return assemble('sub', "x$rd, x0, x$rs", $pc, $labels);
    }

    if ($instr eq 'seqz') {
        my ($rd, $rs) = $rest =~ m/x(\d+),\s*x(\d+)/;
        die "Bad seqz syntax: $rest\n" unless defined $rd;
        return assemble('sltiu', "x$rd, x$rs, 1", $pc, $labels);
    }

    if ($instr eq 'snez') {
        my ($rd, $rs) = $rest =~ m/x(\d+),\s*x(\d+)/;
        die "Bad snez syntax: $rest\n" unless defined $rd;
        return assemble('sltu', "x$rd, x0, x$rs", $pc, $labels);
    }

    if ($instr eq 'sltz') {
        my ($rd, $rs) = $rest =~ m/x(\d+),\s*x(\d+)/;
        die "Bad sltz syntax: $rest\n" unless defined $rd;
        return assemble('slt', "x$rd, x$rs, x0", $pc, $labels);
    }

    if ($instr eq 'sgtz') {
        my ($rd, $rs) = $rest =~ m/x(\d+),\s*x(\d+)/;
        die "Bad sgtz syntax: $rest\n" unless defined $rd;
        return assemble('slt', "x$rd, x0, x$rs", $pc, $labels);
    }

    if ($instr eq 'beqz') {
        my ($rs, $target) = $rest =~ m/x(\d+),\s*(\S+)/;
        die "Bad beqz syntax: $rest\n" unless defined $rs;
        return assemble('beq', "x$rs, x0, $target", $pc, $labels);
    }

    if ($instr eq 'bnez') {
        my ($rs, $target) = $rest =~ m/x(\d+),\s*(\S+)/;
        die "Bad bnez syntax: $rest\n" unless defined $rs;
        return assemble('bne', "x$rs, x0, $target", $pc, $labels);
    }

    if ($instr eq 'blez') {
        my ($rs, $target) = $rest =~ m/x(\d+),\s*(\S+)/;
        die "Bad blez syntax: $rest\n" unless defined $rs;
        return assemble('bge', "x0, x$rs, $target", $pc, $labels);
    }

    if ($instr eq 'bgez') {
        my ($rs, $target) = $rest =~ m/x(\d+),\s*(\S+)/;
        die "Bad bgez syntax: $rest\n" unless defined $rs;
        return assemble('bge', "x$rs, x0, $target", $pc, $labels);
    }

    if ($instr eq 'bltz') {
        my ($rs, $target) = $rest =~ m/x(\d+),\s*(\S+)/;
        die "Bad bltz syntax: $rest\n" unless defined $rs;
        return assemble('blt', "x$rs, x0, $target", $pc, $labels);
    }

    if ($instr eq 'bgtz') {
        my ($rs, $target) = $rest =~ m/x(\d+),\s*(\S+)/;
        die "Bad bgtz syntax: $rest\n" unless defined $rs;
        return assemble('blt', "x0, x$rs, $target", $pc, $labels);
    }

    if ($instr eq 'bgt') {
        my ($rs, $rt, $target) = $rest =~ m/x(\d+),\s*x(\d+),\s*(\S+)/;
        die "Bad bgt syntax: $rest\n" unless defined $rs;
        return assemble('blt', "x$rt, x$rs, $target", $pc, $labels);
    }

    if ($instr eq 'ble') {
        my ($rs, $rt, $target) = $rest =~ m/x(\d+),\s*x(\d+),\s*(\S+)/;
        die "Bad ble syntax: $rest\n" unless defined $rs;
        return assemble('bge', "x$rt, x$rs, $target", $pc, $labels);
    }

    if ($instr eq 'bgtu') {
        my ($rs, $rt, $target) = $rest =~ m/x(\d+),\s*x(\d+),\s*(\S+)/;
        die "Bad bgtu syntax: $rest\n" unless defined $rs;
        return assemble('bltu', "x$rt, x$rs, $target", $pc, $labels);
    }

    if ($instr eq 'bleu') {
        my ($rs, $rt, $target) = $rest =~ m/x(\d+),\s*x(\d+),\s*(\S+)/;
        die "Bad bleu syntax: $rest\n" unless defined $rs;
        return assemble('bgeu', "x$rt, x$rs, $target", $pc, $labels);
    }

    if ($instr eq 'j') {
        my ($target) = $rest =~ m/(\S+)/;
        die "Bad j syntax: $rest\n" unless defined $target;
        return assemble('jal', "x0, $target", $pc, $labels);
    }

    if ($instr eq 'jr') {
        my ($rs) = $rest =~ m/x(\d+)/;
        die "Bad jr syntax: $rest\n" unless defined $rs;
        return assemble('jalr', "x0, x$rs, 0", $pc, $labels);
    }

    if ($instr eq 'ret') {
        return assemble('jalr', 'x0, x1, 0', $pc, $labels);
    }

    if ($instr eq 'call') {
        my ($target) = $rest =~ m/(\S+)/;
        die "Bad call syntax: $rest\n" unless defined $target;
        my $offset    = resolve_offset($target, $pc, $labels);
        my $lo        = $offset & 0xFFF;
        my $lo_signed = sign_extend($lo, 12);
        my $hi        = ($offset - $lo_signed) >> 12;
        my $w1 = assemble('auipc', "x6, $hi",              $pc,     $labels);
        my $w2 = assemble('jalr',  "x1, x6, $lo_signed",   $pc + 4, $labels);
        return ($w1, $w2);
    }

    if ($instr eq 'tail') {
        my ($target) = $rest =~ m/(\S+)/;
        die "Bad tail syntax: $rest\n" unless defined $target;
        my $offset    = resolve_offset($target, $pc, $labels);
        my $lo        = $offset & 0xFFF;
        my $lo_signed = sign_extend($lo, 12);
        my $hi        = ($offset - $lo_signed) >> 12;
        my $w1 = assemble('auipc', "x6, $hi",              $pc,     $labels);
        my $w2 = assemble('jalr',  "x0, x6, $lo_signed",   $pc + 4, $labels);
        return ($w1, $w2);
    }

    return ();
}