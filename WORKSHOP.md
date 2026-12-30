# RISC-V Summit North America 2027

Use a fresh checkout on x86-64 Linux. The workshop targets Ubuntu 20.04,
22.04 and 24.04. Start with Git and GNU Make. Use a path without spaces.
The initial setup needs network access and permission to install missing
Ubuntu packages. Run Make as your regular user.

Before the GitHub release is available, copy the organizer's
`workshop-2027.1-x86_64.tar.zst` into `dl/workshop/` in the new checkout
before running `make workshop-deps`.

## Build and boot

```sh
git clone --depth 1 -b riscv-summit-na-2027 https://github.com/raymo200915/buildroot.git
cd buildroot
make workshop-deps
make qemu_riscv64_virt_optee_llvm_defconfig
make
./output/images/start-qemu-lpad-vector.sh
```

In another terminal, connect to the guest console. QEMU waits for this
connection before starting the guest.

```sh
nc 127.0.0.1 64320
```

Log in as `root`. Test Zicfilp and the crypto APIs inside the guest.

```sh
xtest 1049 4001 4002 4003 4005
```

Check for `Zicfilp landing pads: enabled` and `Vector context switching enabled`
in the first terminal. Check the final test summary in the guest. Crypto API
tests verify results. Use the matching `output/build/optee-os-custom/out/core/tee.elf`
for debugging individual accelerated functions.

## What gets built

`make workshop-deps` checks Ubuntu packages and installs missing ones using
APT. It downloads `workshop-2027.1-x86_64.tar.zst` from the GitHub release
tagged `workshop-2027.1`, verifies it against the checksum in this repository,
relocates it, and tests the tools. To use a local archive, put it in
`dl/workshop/` before setup. The source downloads are separate.

The SDK includes the Bootlin cross toolchain, Clang, LLD, GDB, QEMU,
host tools, sysroot, kernel, device tree and base userspace including
OP-TEE Client and examples. The workshop mode is selected by the
`output/.workshop-sdk` marker. Without it the normal Buildroot rules apply.
Use this SDK with the LLVM workshop defconfig only. For other package or
toolchain configurations use a full build in a separate checkout.

| Component | Source | Build |
| --- | --- | --- |
| OpenSBI | `custom/opensbi` | `make opensbi-rebuild` |
| OP-TEE OS and TA dev kit | `custom/optee-os` | `make optee-os-rebuild` |
| xtest and test TAs | `custom/optee-test` | `make optee-test-rebuild` |
| U-Boot | GitHub snapshot of `dev-optee-mpxy-v5` at `32bdb252fab8` | `make uboot-rebuild` |
| Bare-metal app | `custom/bm-app` | `make` during finalization |

The first build shallow-clones missing custom trees from the branches in
`local.mk`. Subsequent builds keep existing checkouts and local edits.
U-Boot uses the usual `dl/uboot/` cache and `output/build/uboot-*` directory.
Keep patches outside `output/` if you want to retain them across cleans.

After a component rebuild, run `make` to refresh the FIT and disk images.
After TA SDK or compiler flag changes use `make optee-test-dirclean` first
to force a fresh test build.

```sh
make optee-os-rebuild
make optee-test-dirclean
make
```

`make clean` keeps the opt-in and cache. The next build restores the SDK.
`make distclean` removes the opt-in, configuration and Buildroot download
cache. For an existing full build you can use `O=output-workshop` on **every**
Make command and run `./output-workshop/images/start-qemu-lpad-vector.sh`.
The two builds will still share the source checkouts in `custom/`.

## Preparing a release

On the producer machine, complete a clean, trusted full LLVM build for
this branch, including image generation, without enabling workshop mode.
Use the oldest supported host baseline and export the SDK.

```sh
make workshop-sdk
```

The archive and its SHA-256 file are created under `output/images/`.
The exporter removes the rebuildable OP-TEE payloads from the base target
and excludes the full build tree. Review the archive contents, corresponding
sources and license materials before redistribution. For a new SDK, bump
the release version in the Make settings, install script and this guide.
Copy the matching checksum into `support/` and commit it with the release.
Upload the archive to the matching GitHub release. To test before publishing,
place that archive in the test checkout's `dl/workshop/` and run the same
setup and build commands as above.
