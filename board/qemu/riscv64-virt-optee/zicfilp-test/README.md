# Zicfilp standalone QEMU test

Run `./run.sh` after building either supported configuration. It uses only
the compiler and `qemu-system-riscv64` in `output/host/bin`; no Linux,
OpenSBI, U-Boot, or root filesystem is booted.

The default `TOOLCHAIN=auto` prefers LLVM/Clang if it is installed and falls
back to `riscv64-linux-gcc`. Select explicitly when both are present:

```sh
TOOLCHAIN=llvm ./run.sh
TOOLCHAIN=gcc ./run.sh
```

`CC` and `QEMU` may be used to supply paths outside the current Buildroot
output directory. LLVM is invoked with experimental Zicfilp 1.0 spelling
(`-march=rv64gc_zicfilp1p0 -menable-experimental-extensions`); GCC is invoked
with its standard spelling (`-march=rv64gc_zicfilp`). The GCC path requires a
GCC 15+ and GNU Binutils 2.45+ toolchain.

The assembly explicitly carries `GNU_PROPERTY_RISCV_FEATURE_1_AND` with its
unlabeled-LPAD bit set. The runner uses the selected toolchain's `readelf -n`
(or `READELF` when set) and requires that property to be present in each final
ELF before QEMU is started. GNU readelf calls the bit `CFI_LP_UNLABELED`, while
llvm-readelf calls it `ZICFILP-unlabeled`. This makes the test cover final-ELF
property propagation in addition to the runtime LPAD behavior.

For the LLVM path, the runner also verifies LLD's AND merge rule. It links an
object that carries the unlabeled-LPAD property with a deliberately unmarked
object, and requires the resulting ELF to have no LPAD property.

The test enables `MSECCFG.MLPE` itself because it runs in M-mode. It then
checks both of these cases:

1. A tracked indirect call to a four-byte-aligned `lpad 0` succeeds.
2. A tracked indirect call to a non-`lpad` instruction traps with the
   software-check exception (`mcause = 18`, `mtval = 2`).

QEMU is started with `-cpu rv64,zicfilp=true,smepmp=true`. `smepmp=true` is
needed because QEMU exposes the M-mode LPE control bit through `mseccfg`,
which is provided by Smepmp. No vector or crypto CPU extensions are required.
