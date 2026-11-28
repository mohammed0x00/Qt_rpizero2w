#!/usr/bin/env bash
# Compile and link C and C++ test programs against the completed sysroot and
# check the ELF machine and Bookworm ABI limits.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

test_dir="$(mktemp -d)"
printf '%s\n' 'int main(void) { return 0; }' > "$test_dir/test.c"
printf '%s\n' '#include <iostream>' 'int main() { std::cout << "Pi Zero 2 W\n"; }' > "$test_dir/test.cpp"

"$TOOLCHAIN_ROOT/bin/aarch64-none-linux-gnu-gcc" --sysroot="$ROOT/sysroot" -mcpu=cortex-a53 \
    "$test_dir/test.c" -o "$test_dir/test-c" \
    || die "The C compiler could not link against the completed Bookworm sysroot"
verify_aarch64_elf "$test_dir/test-c"
c_abi="$(verify_bookworm_abi "$test_dir/test-c")"; echo "$c_abi"

"$TOOLCHAIN_ROOT/bin/aarch64-none-linux-gnu-g++" --sysroot="$ROOT/sysroot" -mcpu=cortex-a53 \
    "$test_dir/test.cpp" -o "$test_dir/test-cxx" \
    || die "The C++ compiler could not link against the completed Bookworm sysroot"
verify_aarch64_elf "$test_dir/test-cxx"
cxx_abi="$(verify_bookworm_abi "$test_dir/test-cxx")"; echo "$cxx_abi"
rm -rf -- "$test_dir"
summary "- Toolchain test: C (${c_abi#ABI requirements: }) and C++ (${cxx_abi#ABI requirements: }) link OK"
