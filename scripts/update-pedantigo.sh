#!/bin/bash
# Local use only: `make update-pedantigo` (pre-commit and `make check`).
#
# Brings third_party/pedantigo to the exact latest main, so a compile check never
# runs against a stale or amended clone. third_party/ is gitignored and disposable.
# Unlike setup.sh it never runs `go mod tidy`, so go.mod/go.sum are not mutated.
#
# The GitHub Actions benchmark workflows do not use this script: they call
# `make bench`, which runs setup.sh (an existing clone is left as it is, because
# the PR benchmark workflow pre-clones the PR branch).
set -e

THIRD_PARTY="third_party"
DEST="$THIRD_PARTY/pedantigo"

mkdir -p "$THIRD_PARTY"

if [ -d "$DEST/.git" ]; then
    echo "Refreshing pedantigo in $DEST to the latest main (force)..."
    git -C "$DEST" fetch --force --tags --depth 1 origin main
    git -C "$DEST" reset --hard FETCH_HEAD
    git -C "$DEST" clean -ffdx
else
    echo "Cloning pedantigo..."
    rm -rf "$DEST"
    git clone --depth 1 https://github.com/Pedantigo/pedantigo.git "$DEST"
fi

# Pedantigo is only ever benchmarked against V2 - never V1. Fail loudly if the
# clone is not a V2 module, instead of surfacing a confusing module-path-mismatch
# build error later.
if ! grep -qE '^module .*/pedantigo/v2$' "$DEST/go.mod"; then
    echo "ERROR: $DEST is not a V2 pedantigo module. Its go.mod declares:" >&2
    head -1 "$DEST/go.mod" >&2
    echo "Expected a module path ending in /pedantigo/v2." >&2
    exit 1
fi
echo "pedantigo V2 module confirmed: $(head -1 "$DEST/go.mod")"
