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

# Use the compiler as a static analyzer: build every subproject with
# aggressive warnings enabled and fail on any diagnostic.
for proj in "${SUBPROJECTS[@]}"; do
    clean common "$proj"    # libcommon gets rebuilt with each subproject
    AGGRESSIVE_WARNINGS=y make -C "${REPO_DIR}/${proj}"
    clean "$proj"
done

# Run the libcommon unit tests without sanitizers.
# TODO: also run them with sanitizers enabled
# TODO: write more libcommon tests
clean common
SANITIZERS=n make -C "${REPO_DIR}/common" test
clean common
