#!/bin/sh
#
# Verify that the objects in a RISC-V libgcc archive preserve the landing-pad
# GNU property required by a protected final ELF.
#

set -eu

ar=$1
readelf=$2
archive=$3
tmpdir=$(mktemp -d)
status=0

cleanup()
{
	rm -rf "$tmpdir"
}
trap cleanup EXIT HUP INT TERM

(cd "$tmpdir" && "$ar" x "$archive")

for object in "$tmpdir"/*.o; do
	if ! "$readelf" -n "$object" 2>/dev/null | \
		grep -Eq 'CFI_LP_UNLABELED|ZICFILP-unlabeled'; then
		echo "ERROR: $(basename "$object") in $archive lacks CFI_LP_UNLABELED" >&2
		status=1
	fi
done

if [ "$status" -ne 0 ]; then
	echo "ERROR: the internal GCC runtime is not fully Zicfilp protected" >&2
	exit "$status"
fi
