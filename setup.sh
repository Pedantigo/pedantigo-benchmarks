#!/bin/bash
set -e

THIRD_PARTY="third_party"
DEST="$THIRD_PARTY/pedantigo"

# Which pedantigo to benchmark against. Defaults to the latest main; override to
# pin a tag/branch/commit, e.g. PEDANTIGO_REF=v2.1.5 (GitHub Actions pass the
# dispatched version here, same as a release benchmark run).
PEDANTIGO_REPO="${PEDANTIGO_REPO:-https://github.com/Pedantigo/pedantigo.git}"
PEDANTIGO_REF="${PEDANTIGO_REF:-main}"

# Create third_party directory
mkdir -p "$THIRD_PARTY"

# Always force the clone to the exact latest $PEDANTIGO_REF. third_party/ is
# gitignored and disposable, and upstream may amend/force-push, so we hard-reset
# rather than trust whatever happens to be on disk (a stale clone is a common
# source of "it builds here but not in CI" drift).
if [ -d "$DEST/.git" ]; then
    echo "Refreshing pedantigo in $DEST to $PEDANTIGO_REF (force)..."
    git -C "$DEST" fetch --force --tags --depth 1 origin "$PEDANTIGO_REF"
else
    echo "Cloning pedantigo ($PEDANTIGO_REF)..."
    rm -rf "$DEST"
    git clone --depth 1 "$PEDANTIGO_REPO" "$DEST"
    git -C "$DEST" fetch --force --tags --depth 1 origin "$PEDANTIGO_REF"
fi
git -C "$DEST" reset --hard FETCH_HEAD
git -C "$DEST" clean -ffdx

# Pedantigo is only ever benchmarked against V2 — never V1. Fail loudly if the
# refreshed clone is not a V2 module, instead of surfacing a confusing
# module-path-mismatch build error later.
if ! grep -qE '^module .*/pedantigo/v2$' "$DEST/go.mod"; then
    echo "ERROR: $DEST is not a V2 pedantigo module. Its go.mod declares:" >&2
    head -1 "$DEST/go.mod" >&2
    echo "Expected a module path ending in /pedantigo/v2 (ref: $PEDANTIGO_REF)." >&2
    exit 1
fi
echo "pedantigo V2 module confirmed: $(head -1 "$DEST/go.mod")"

# go mod tidy mutates go.mod/go.sum, so skip it for pure compile checks
# (SKIP_TIDY=1, used by `make check` / pre-commit). Also skip when vendoring.
if [ "${SKIP_TIDY:-0}" = "1" ]; then
    echo "Skipping go mod tidy (SKIP_TIDY=1)"
elif [ ! -d "vendor" ]; then
    echo "Running go mod tidy..."
    go mod tidy
else
    echo "Using vendored dependencies"
fi

echo "Setup complete!"
