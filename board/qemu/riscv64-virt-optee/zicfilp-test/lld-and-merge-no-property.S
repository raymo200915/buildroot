/*
 * Deliberately has no .note.gnu.property section.  Together with the main
 * test object, this checks that LLD clears the RISC-V FEATURE_1_AND result.
 */
        .section .text, "ax"
        .globl lld_and_merge_no_property
lld_and_merge_no_property:
        ret
