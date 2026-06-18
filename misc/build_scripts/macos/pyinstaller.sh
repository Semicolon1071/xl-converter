#!/usr/bin/env bash

set -euo pipefail

PYINSTALLER_TAG=v6.11.1
RUN_DIR=$(pwd)
TEMP_DIR=$(mktemp -d)
PYINSTALLER_DIR="$TEMP_DIR/pyinstaller"

trap 'rm -rf "${TEMP_DIR}"' EXIT

if ! command -v uv >/dev/null 2>&1; then
    echo "uv was not found in PATH" >&2
    exit 1
fi

if [[ -x "/opt/local/bin/clang-mp-17" ]]; then
    export CC="/opt/local/bin/clang-mp-17"
fi
unset ARCHFLAGS CFLAGS LDFLAGS
export MACOSX_DEPLOYMENT_TARGET=11.0

git clone -b "$PYINSTALLER_TAG" --depth 1 https://github.com/pyinstaller/pyinstaller.git "$PYINSTALLER_DIR"
cd "$PYINSTALLER_DIR/bootloader"
uv run --project "$RUN_DIR" python waf all --universal2 --clang
cd "$PYINSTALLER_DIR"
uv pip install --project "$RUN_DIR" .
cd "$RUN_DIR"
