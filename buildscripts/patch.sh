#!/bin/bash -e

# Applies patches/<dependency>/ to deps/<dependency>, each reset to its pinned source first.
#
# --check: only tries them. Goes on after a patch that does not apply, names every one that failed,
# and leaves the sources unpatched. A later patch may fail only because it builds on an earlier one.

check=0
[ "$1" == "--check" ] && check=1

PATCHES=(patches/*)
ROOT=$(pwd)
failed=()

for dep_path in "${PATCHES[@]}"; do
    if [ -d "$dep_path" ]; then
        patches=($dep_path/*)
        dep=$(echo $dep_path |cut -d/ -f 2)
        cd deps/$dep
        echo Patching $dep
        git reset --hard
        for patch in "${patches[@]}"; do
            echo Applying $patch
            if ! git apply "$ROOT/$patch"; then
                [ $check -eq 1 ] || exit 1
                failed+=("$patch")
            fi
        done
        [ $check -eq 1 ] && git reset --hard
        cd $ROOT
    fi
done

if [ ${#failed[@]} -gt 0 ]; then
    echo "These patches do not apply to the pinned sources:"
    printf '  %s\n' "${failed[@]}"
    exit 1
fi

exit 0
