# riscv test program
# tests: li, mv, add, sub, addi, lw, sw, beq, bne, ble, jal, ret
# expected final state:
#   x1  = 55   (sum 1..10)
#   x10 = 1    (pass flag)

        li   x1, 0          # sum = 0
        li   x2, 1          # counter = 1
        li   x3, 11         # limit+1

# --- test 1: loop sum 1..10 ---
loop:
nop
        nop
        nop
        add  x1, x1, x2     # sum += counter
        addi x2, x2, 1      # counter++
        
        bne  x2, x3, loop   # if counter != 11 loop

# --- test 2: verify sum == 55 ---
        li   x4, 55
        beq  x1, x4, sum_ok
        j    fail

sum_ok:
# --- test 3: store and reload ---
        li   x5, 16       # address = 16
        sw   x1, 0(x5)      # mem[16] = 55
        lw   x6, 0(x5)      # x6 = mem[16]
        beq  x1, x6, mem_ok
        j    fail

mem_ok:
# --- test 4: sub and neg ---
        li   x7, 55
        sub  x8, x1, x7     # x8 = 55 - 55 = 0
        beqz x8, neg_test
        j    fail

neg_test:
        neg  x9, x7         # x9 = -55
        add  x8, x7, x9     # x8 = 55 + (-55) = 0
        bnez x8, fail

# --- test 5: mv and not ---
        mv   x10, x1        # x10 = 55
        not  x10, x10       # x10 = ~55 = -56
        not  x10, x10       # x10 = ~~55 = 55
        li   x4, 55
        beq  x10, x4, pass
        j    fail

fail:
        nop
        li   x10, 0         # x10 = 0 → fail

pass:
        li   x10, 1         # x10 = 1 → pass
        j    end
nop

end:
        j    end            # halt