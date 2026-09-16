#!/bin/sh
# Build and run the two standalone Zicfilp cases with Buildroot's host tools.
#
# TOOLCHAIN=auto (default) prefers Clang when present, otherwise RISC-V GCC.
# TOOLCHAIN=llvm or TOOLCHAIN=gcc selects one explicitly. CC and QEMU may
# override the selected compiler and emulator paths.
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
buildroot_dir=$(CDPATH= cd -- "$script_dir/../../../.." && pwd)
host_bin="$buildroot_dir/output/host/bin"
build_dir="$script_dir/build"
toolchain=${TOOLCHAIN:-auto}
cc=${CC:-}
qemu=${QEMU:-"$host_bin/qemu-system-riscv64"}
readelf=${READELF:-}

if [ -z "$cc" ]; then
        case "$toolchain" in
        auto)
                if [ -x "$host_bin/clang" ]; then
                        toolchain=llvm
                        cc="$host_bin/clang"
                else
                        toolchain=gcc
                        cc="$host_bin/riscv64-linux-gcc"
                fi
                ;;
        llvm) cc="$host_bin/clang" ;;
        gcc)  cc="$host_bin/riscv64-linux-gcc" ;;
        *)    echo "TOOLCHAIN must be auto, llvm, or gcc" >&2; exit 2 ;;
        esac
elif [ "$toolchain" = auto ]; then
        if "$cc" --version 2>/dev/null | grep -qi clang; then
                toolchain=llvm
        else
                toolchain=gcc
        fi
fi

[ -x "$cc" ] || { echo "compiler not found: $cc" >&2; exit 2; }
[ -x "$qemu" ] || { echo "QEMU not found: $qemu" >&2; exit 2; }

if [ -z "$readelf" ]; then
        case "$toolchain" in
        llvm) readelf="$host_bin/llvm-readelf" ;;
        gcc)  readelf="$host_bin/riscv64-linux-readelf" ;;
        esac
fi
[ -x "$readelf" ] || { echo "readelf not found: $readelf" >&2; exit 2; }

mkdir -p "$build_dir"

build_case()
{
        name=$1
        extra_define=$2
        case "$toolchain" in
        llvm)
                "$cc" --target=riscv64-unknown-elf \
                        -march=rv64gc_zicfilp1p0 -menable-experimental-extensions \
                        -nostdlib -fuse-ld=lld -Wl,-Ttext=0x80000000 \
                        $extra_define "$script_dir/zicfilp.S" -o "$build_dir/$name.elf"
                ;;
        gcc)
                "$cc" -march=rv64gc_zicfilp -mabi=lp64d \
                        -nostdlib -static -fno-pie -no-pie -Wl,-Ttext=0x80000000 \
                        $extra_define "$script_dir/zicfilp.S" -o "$build_dir/$name.elf"
                ;;
        *)
                echo "unsupported compiler family: $toolchain" >&2
                exit 2
                ;;
        esac
}

check_lpad_property()
{
        name=$1
        notes="$build_dir/$name.notes"

        "$readelf" -n "$build_dir/$name.elf" >"$notes"
        if ! has_lpad_property "$notes"; then
                cat "$notes" >&2
                echo "${name}: GNU_PROPERTY_RISCV_FEATURE_1_AND lacks CFI_LP_UNLABELED" >&2
                exit 1
        fi
        echo "PASS: ${name} has GNU_PROPERTY_RISCV_FEATURE_1_AND (CFI_LP_UNLABELED)"
}

has_lpad_property()
{
        notes=$1
        grep -Eq 'NT_GNU_PROPERTY_TYPE_0|GNU_PROPERTY_RISCV_FEATURE_1_AND' "$notes" &&
                grep -Eq 'CFI_LP_UNLABELED|ZICFILP-unlabeled' "$notes"
}

check_lld_and_merge()
{
        property_obj="$build_dir/lld-and-merge-property.o"
        plain_obj="$build_dir/lld-and-merge-no-property.o"
        elf="$build_dir/lld-and-merge.elf"
        notes="$build_dir/lld-and-merge.notes"

        "$cc" --target=riscv64-unknown-elf \
                -march=rv64gc_zicfilp1p0 -menable-experimental-extensions \
                -c "$script_dir/zicfilp.S" -o "$property_obj"
        "$cc" --target=riscv64-unknown-elf \
                -march=rv64gc \
                -c "$script_dir/lld-and-merge-no-property.S" -o "$plain_obj"
        "$readelf" -n "$property_obj" >"$notes"
        if ! has_lpad_property "$notes"; then
                cat "$notes" >&2
                echo "LLD AND merge: property input is missing CFI_LP_UNLABELED" >&2
                exit 1
        fi

        "$cc" --target=riscv64-unknown-elf \
                -nostdlib -fuse-ld=lld -Wl,-Ttext=0x80000000 \
                "$property_obj" "$plain_obj" -o "$elf"
        "$readelf" -n "$elf" >"$notes"
        if has_lpad_property "$notes"; then
                cat "$notes" >&2
                echo "LLD AND merge: property survived an input without it" >&2
                exit 1
        fi
        echo "PASS: LLD AND merge clears CFI_LP_UNLABELED for an unmarked input"
}

run_case()
{
        name=$1
        expected=$2
        log="$build_dir/$name.log"

        set +e
        "$qemu" -machine virt -bios none \
                -cpu rv64,zicfilp=true,smepmp=true -m 128M -smp 1 \
                -kernel "$build_dir/$name.elf" -nographic >"$log" 2>&1
        status=$?
        set -e

        if [ "$status" -ne 0 ] || ! grep -Fq "$expected" "$log"; then
                cat "$log" >&2
                echo "${name}: failed (QEMU status ${status})" >&2
                exit 1
        fi
        cat "$log"
}

build_case lpad-success ""
build_case non-lpad-trap "-DBAD_TARGET"

check_lpad_property lpad-success
check_lpad_property non-lpad-trap

if [ "$toolchain" = llvm ]; then
        check_lld_and_merge
fi

run_case lpad-success "PASS: indirect call reached LPAD"
run_case non-lpad-trap "PASS: non-LPAD indirect target raised software-check exception"

echo "Zicfilp standalone test (${toolchain}): PASS"
