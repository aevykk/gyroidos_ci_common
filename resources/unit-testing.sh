#!/usr/bin/env bash

# Jenkins executes this script before it builds the gyroidos image (i.e. pre-yocto).
# If this script exits with a non-zero code, the whole pipeline fails.
# Right now it is used to execute the unit tests in libcommon
# However, it can be extended and used for any pre-build-time task (fuzzing, other tests, etc).

#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "usage: $0 <repo-dir>" >&2
    exit 1
fi

REPO_DIR="$(realpath -e "$1")"
[[ -d $REPO_DIR ]] || { echo "not a directory: $1" >&2; exit 1; }
SUBPROJECTS=(common control converter daemon scd)

clean() {
    for proj in "$@"; do
        make -C "${REPO_DIR}/${proj}" clean
    done
}

# Build every subproject with the given make command, cleaning before and after.
# libcommon is cleaned too, since each subproject rebuilds it.
build_each() {
    for proj in "${SUBPROJECTS[@]}"; do
        clean common "$proj"
        "$@" -C "${REPO_DIR}/${proj}"
        clean "$proj"
    done
}

# Use the compiler as a static analyzer: fail on any warning.
build_each env AGGRESSIVE_WARNINGS=y make

# Clang static analyzer, LSB hosted mode
make -C "$REPO_DIR" clean
scan-build --status-bugs make -C "$REPO_DIR" -j"$(nproc)" -f Makefile_lsb SYSTEMD=y
make -C "$REPO_DIR" clean

# Clang static analyzer, GyroidOS Yocto build
build_each scan-build --status-bugs make -j"$(nproc)" A_B_UPDATE=y SCHSM=y BNSE=y

# Run the libcommon unit tests without sanitizers.
# TODO: also run them with sanitizers enabled
# TODO: write more libcommon tests
clean common
SANITIZERS=n make -C "${REPO_DIR}/common" -j"$(nproc)" test
clean common
