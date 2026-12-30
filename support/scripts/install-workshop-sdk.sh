#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
out=$1
cache=$2
archive=$3
mode=$4
hashfile="$PWD/support/$archive.sha256"
digest=$(cut -d' ' -f1 "$hashfile")
marker="$out/.workshop-sdk"
fail() { echo "Workshop: $*" >&2; exit 1; }
[[ $(uname -sm) == 'Linux x86_64' ]] || fail "requires Linux x86-64"
[[ $out != *[[:space:]]* ]] || fail "Buildroot requires a path without spaces"
if [[ -f $marker ]]; then
    [[ $(cat "$marker") == "$digest" ]] || fail "SDK changed. Use a fresh output directory."
    if [[ -f "$out/host/share/buildroot/sdk-location" ]]; then
        [[ $(cat "$out/host/share/buildroot/sdk-location") == "$out/host" ]] ||
            fail "Output moved. Run make clean and rebuild."
        echo "Workshop SDK ready in $out"
        exit 0
    fi
fi
for dir in host target images staging; do
    if [[ -e $out/$dir || -L $out/$dir ]]; then
        fail "Refusing to overwrite $out/$dir. Use a fresh checkout or pass O=output-workshop to each make command."
    fi
done
if [[ $mode == setup ]]; then
    . /etc/os-release
    case "$ID:$VERSION_ID" in
        ubuntu:20.04|ubuntu:22.04|ubuntu:24.04) ;;
        *) echo "Warning: untested host $PRETTY_NAME" >&2 ;;
    esac
    packages=(build-essential git ca-certificates cmake curl wget rsync cpio unzip
        file bc bison flex swig xxd python3 libssl-dev libgnutls28-dev zstd netcat-openbsd
        libncurses-dev libmpfr6 uuid-dev patch diffutils perl tar gzip bzip2 xz-utils gawk pkg-config)
    missing=()
    for pkg in "${packages[@]}"; do
        if ! dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'install ok installed'; then
            missing+=("$pkg")
        fi
    done
    if (( ${#missing[@]} )); then
        sudo=()
        if (( EUID )); then sudo=(sudo); fi
        "${sudo[@]}" apt-get update
        "${sudo[@]}" apt-get install -y --no-install-recommends "${missing[@]}"
    fi
fi
unset PYTHONHOME PYTHONPATH LD_LIBRARY_PATH
mkdir -p "$cache"
stage=$(mktemp -d "$out/.install.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
if [[ ! -f $cache/$archive ]]; then
    url="https://github.com/raymo200915/buildroot/releases/download/workshop-2027.1"
    curl --proto '=https' --proto-redir '=https' -fL --retry 3 "$url/$archive" -o "$stage/$archive"
    (cd "$stage" && sha256sum -c "$hashfile")
    mv "$stage/$archive" "$cache/"
else
    (cd "$cache" && sha256sum -c "$hashfile")
fi
tar --zstd -xf "$cache/$archive" -C "$stage"
host="$stage/host"
"$host/relocate-sdk.sh" "$out/host"
for tool in riscv64-linux-gcc clang ld.lld riscv64-linux-gdb qemu-system-riscv64; do
    "$host/bin/$tool" --version | sed -n '1p'
done
"$host/bin/python3" -c 'import cryptography, elftools'
"$host/bin/qemu-system-riscv64" -machine "virt,dumpdtb=$stage/test.dtb" \
    -cpu rv64,zicfilp=true,smepmp=true,zkr=on,v=true,zvkng=true,zvbb=true -nographic -bios none \
    -device virtio-net-pci,netdev=net0 -netdev user,id=net0
echo 'int main(void) { return 0; }' | "$host/bin/riscv64-linux-gcc" -x c - -o "$stage/test.elf"
"$host/bin/riscv64-linux-readelf" -h "$stage/test.elf" | grep 'RISC-V'
mv "$stage"/{host,target,images} "$out/"
ln -s host/riscv64-buildroot-linux-gnu/sysroot "$out/staging"
echo "$digest" > "$marker"
echo "Workshop SDK ready in $out"
