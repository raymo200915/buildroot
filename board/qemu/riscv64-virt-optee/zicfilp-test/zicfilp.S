/*
 * Minimal M-mode Zicfilp test for QEMU virt.
 *
 * Build once normally for the LPAD-success case, and once with BAD_TARGET
 * defined for the software-check-exception case.  MSECCFG.MLPE is used
 * because this test executes entirely in M-mode.
 */

        /*
         * GNU_PROPERTY_RISCV_FEATURE_1_AND with
         * GNU_PROPERTY_RISCV_FEATURE_1_CFI_LP_UNLABELED set.  Keep this
         * explicit: this test is pure assembly, so compiler-generated CFI
         * metadata is not available to feed the linker.
         */
        .section .note.gnu.property, "a"
        .balign 8
        .word   4                       /* namesz */
        .word   16                      /* descsz */
        .word   5                       /* NT_GNU_PROPERTY_TYPE_0 */
        .asciz  "GNU"
        .balign 8
        .word   0xc0000000              /* RISCV_FEATURE_1_AND */
        .word   4                       /* pr_datasz */
        .word   1                       /* CFI_LP_UNLABELED */
        .word   0                       /* descriptor padding */

        .section .text.init, "ax"
        .globl _start
        .option norvc
_start:
        la      t0, trap_handler
        csrw    mtvec, t0

        /* Set MSECCFG.MLPE (bit 10): enable forward CFI in M-mode. */
        li      t0, (1 << 10)
        csrs    0x747, t0

#ifdef BAD_TARGET
        la      t1, non_lpad_target
#else
        la      t1, lpad_target
#endif
        /* t1 is neither ra, t0, nor t2: this is a tracked indirect call. */
        jalr    ra, 0(t1)

        la      a0, pass_lpad
        jal     ra, puts
        jal     ra, pass_exit

        .balign 4
lpad_target:
        lpad    0
        ret

        .balign 4
non_lpad_target:
        /* The test must trap before this instruction executes. */
        la      a0, non_lpad_reached
        jal     ra, puts
        jal     ra, fail_exit

        /* A trap taken while the indirect-call LPAD is expected inherits ELP. */
        .balign 4
trap_handler:
        lpad    0
        csrr    t0, mcause
        li      t1, 18                  /* software-check exception */
        bne     t0, t1, unexpected_trap
        csrr    t0, mtval
        li      t1, 2                   /* forward-CFI failure code */
        bne     t0, t1, unexpected_trap
        la      a0, pass_trap
        jal     ra, puts
        jal     ra, pass_exit

unexpected_trap:
        la      a0, fail_trap
        jal     ra, puts
        jal     ra, fail_exit

/* Polled 16550 UART at QEMU virt address 0x10000000. */
puts:
        li      t0, 0x10000000
1:
        lbu     t1, 0(a0)
        beqz    t1, 3f
2:
        lbu     t2, 5(t0)
        andi    t2, t2, 0x20
        beqz    t2, 2b
        sb      t1, 0(t0)
        addi    a0, a0, 1
        j       1b
3:
        ret

/* QEMU virt's SiFive test device exits on 0x5555 (pass) or 0x3333 (fail). */
pass_exit:
        li      t0, 0x100000
        li      t1, 0x5555
        sw      t1, 0(t0)
4:      wfi
        j       4b

fail_exit:
        li      t0, 0x100000
        li      t1, 0x3333
        sw      t1, 0(t0)
5:      wfi
        j       5b

        .section .rodata, "a"
pass_lpad:
        .asciz "PASS: indirect call reached LPAD\n"
pass_trap:
        .asciz "PASS: non-LPAD indirect target raised software-check exception (mcause=18, mtval=2)\n"
non_lpad_reached:
        .asciz "FAIL: non-LPAD target executed\n"
fail_trap:
        .asciz "FAIL: unexpected trap\n"
