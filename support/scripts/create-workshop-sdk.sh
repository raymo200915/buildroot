#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Run only on a trusted, finished LLVM build. Never export the build tree.
set -euo pipefail
out=$(realpath "$1")
dest=$2
test -f "$out/host/bin/qemu-system-riscv64"
test -f "$out/host/share/qemu/efi-virtio.rom"
test -f "$out/build/optee-test-custom/.stamp_installed"
test -f "$out/build/optee-os-custom/.stamp_installed"
test -f "$out/images/sdcard.img"
test -f "$out/host/bin/clang-22.br_real"
test -f "$out/target/boot/Image"
test -f "$out/target/boot/qemu_rv64_virt_domain.dtb"
test ! -e "$out/.workshop-sdk" || { echo "Use a full build to create the SDK" >&2; exit 1; }
mkdir -p "$(dirname "$dest")"
stage=$(mktemp -d "$out/.sdk.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
# Keep the Bootlin toolchain, host utilities, TA build dependencies and
# sysroot. Skip the compiler development archives and unrelated firmware.
rsync -aH --exclude='__pycache__' --exclude='*.pyc' \
    --include='/share/qemu/efi-virtio.rom' --exclude='/share/qemu/*' --exclude='/share/doc/' --exclude='/share/man/' \
    --exclude='/share/gettext' --exclude='/lib/*.la' --exclude='/lib/rustlib/' --exclude='/lib/cmake/' --exclude='/lib/*.a' \
    --exclude='/lib/*rust*' --exclude='/lib/libclang*' --exclude='/lib/libLTO*' \
    --exclude='/lib/liblld*' --exclude='/include/llvm*' --exclude='/include/clang*' \
    --exclude='/include/lld/' --exclude='/include/mlir/' \
    --exclude='/riscv64-*/sysroot/lib/optee/' \
    --exclude='/riscv64-*/sysroot/usr/lib/libLLVM*.a' \
    --exclude='/riscv64-*/sysroot/usr/lib/libclang*.a' \
    --exclude='/riscv64-*/sysroot/usr/lib/liblld*.a' \
    --exclude='/riscv64-*/sysroot/usr/lib/cmake/' \
    --exclude='/riscv64-*/sysroot/usr/include/llvm*' \
    --include='/bin/riscv64-*' --include='/bin/toolchain-wrapper*' \
    --include='/bin/clang' --include='/bin/clang++' --include='/bin/clang-22' \
    --include='/bin/clang*.br_real' --include='/bin/ld.lld' \
    --include='/bin/llvm-ar' --include='/bin/llvm-ranlib' --include='/bin/llvm-nm' \
    --include='/bin/llvm-obj*' --include='/bin/llvm-read*' --include='/bin/llvm-size' \
    --include='/bin/llvm-strip' --include='/bin/llvm-strings' --include='/bin/llvm-addr2line' \
    --include='/bin/llvm-symbolizer' --include='/bin/qemu-system-riscv64' \
    --exclude='/bin/llvm*' --exclude='/bin/clang*' --exclude='/bin/qemu*' \
    --exclude='/bin/rust*' --exclude='/bin/cargo*' --exclude='/bin/lld*' \
    --exclude='/bin/ld64.lld' --exclude='/bin/wasm-ld' --exclude='/bin/opt' \
    --exclude='/bin/llc' --exclude='/bin/lli*' --exclude='/bin/bugpoint' \
    "$out/host/" "$stage/host/"
# Exclude the payloads that will be installed from the participants' sources.
for pkg in optee-os optee-test; do
    cut -d, -f2 "$out/build/$pkg-custom/.files-list.txt" >> "$stage/exclude"
done
sed -i 's|^\./|/|' "$stage/exclude"
rsync -aH --exclude-from="$stage/exclude" "$out/target/" "$stage/target/"
test ! -e "$stage/target/usr/bin/xtest"
mkdir "$stage/images"
cp "$stage/target/boot/"{Image,qemu_rv64_virt_domain.dtb} "$stage/images/"
# Normalize the producer's paths before archiving, then relocate on install.
install -m 755 support/misc/relocate-sdk.sh "$stage/host/"
# Python embeds paths to the producer's temporary build directory.
sed -i "s|$out/build/host-python3-[0-9.]*|/usr/src/python|g" \
    "$stage"/host/lib/python*/{config-*/Makefile,_sysconfigdata*.py}
echo "$out/host" > "$stage/host/share/buildroot/sdk-location"
"$stage/host/relocate-sdk.sh" /opt/riscv-workshop/host
tar -C "$stage" --owner=0 --group=0 --numeric-owner -cf - host target images |
    zstd -q -T2 -3 -o "$stage/sdk.tar.zst"
chmod 644 "$stage/sdk.tar.zst"
mv "$stage/sdk.tar.zst" "$dest"
(cd "$(dirname "$dest")" && sha256sum "$(basename "$dest")" | tee "$(basename "$dest").sha256")
