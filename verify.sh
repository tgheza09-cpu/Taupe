#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
testdir="$(mktemp -d)"
trap 'rm -rf "$testdir"' EXIT
version=$(python3 -c 'from tools.config import VERSION;print(VERSION)')
app="out/Taupe-$version/Taupe.app"
if [[ $(uname -s) == Darwin ]]; then
 cc -O2 tests/safety.c -o "$testdir/test"
 cc -O2 tests/migration.c -o "$testdir/migration"
 codesign --verify --deep --strict --verbose=2 "$app"
 xcrun clang -fobjc-arc -fblocks -framework Cocoa -framework WebKit -framework ApplicationServices -framework CoreGraphics -framework CoreFoundation tests/mac.m -o "$testdir/json"
 "$testdir/json"
else
 options=(-O2 -Wall -Wextra -Werror -Wno-unused-function -Wno-deprecated-declarations)
 cc "${options[@]}" tests/safety.c -lcrypto -o "$testdir/test"
 cc "${options[@]}" tests/migration.c -lcrypto -o "$testdir/migration"
 python3 tests/package.py
fi
"$testdir/test"
"$testdir/migration" "$testdir"
node tests/ui.cjs "$app/Contents/Resources/ui/index.html"
