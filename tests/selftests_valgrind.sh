#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT/build"
BIN="$BUILD_DIR/wolf3d_port_valgrind"

if ! command -v valgrind >/dev/null 2>&1; then
  echo "valgrind is required but not installed"
  exit 1
fi

mkdir -p "$BUILD_DIR"

gcc -std=c17 -Wall -Wextra -Werror -g -O0 \
  -I"$ROOT/include" \
  "$ROOT/src/main.c" \
  "$ROOT/src/platform/platform_stub.c" \
  "$ROOT/src/platform/filesystem.c" \
  "$ROOT/src/core/assets.c" \
  -o "$BIN"

MODES=(
  rlew
  carmack
  decompression-failures
  map-helpers
  map-loaded-validation-helpers
  map-plane-decode
  map-plane-header-bytes
  map-plane-header-helpers
  map-plane-table-helpers
  map-summary-helpers
  map-validation
  present-map-helpers
)

for mode in "${MODES[@]}"; do
  set +e
  OUTPUT="$(valgrind --error-exitcode=99 --leak-check=full \
    --errors-for-leak-kinds=definite \
    "$BIN" "--self-test-$mode" 2>"$BUILD_DIR/valgrind_$mode.log")"
  STATUS=$?
  set -e

  if [[ $STATUS -ne 0 ]]; then
    if [[ $STATUS -eq 99 ]]; then
      echo "valgrind reported errors in --self-test-$mode"
    else
      echo "--self-test-$mode failed under valgrind (exit $STATUS)"
    fi
    cat "$BUILD_DIR/valgrind_$mode.log"
    echo "got: $OUTPUT"
    exit 1
  fi

  if [[ "$OUTPUT" != *" ok"* ]]; then
    echo "missing success output for --self-test-$mode"
    echo "got: $OUTPUT"
    exit 1
  fi

  rm -f "$BUILD_DIR/valgrind_$mode.log"
  echo "valgrind clean: --self-test-$mode"
done

echo "selftests valgrind passed"
