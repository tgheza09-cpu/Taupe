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
 flags=()
 if [[ -d "$app/Contents/Frameworks/Sparkle.framework" ]]; then
  flags=(-DTAUPE_SPARKLE=1 -F"$PWD/.sdk/2.11.0" -framework Sparkle -Wl,-rpath,"$PWD/$app/Contents/Frameworks")
 fi
 xcrun clang ${flags[@]+"${flags[@]}"} -fobjc-arc -fblocks -framework Cocoa -framework WebKit -framework ApplicationServices -framework CoreGraphics -framework CoreFoundation tests/mac.m -o "$testdir/json"
 "$testdir/json"
else
 options=(-O2 -Wall -Wextra -Werror -Wno-unused-function -Wno-deprecated-declarations)
 cc "${options[@]}" tests/safety.c -lcrypto -o "$testdir/test"
 cc "${options[@]}" tests/migration.c -lcrypto -o "$testdir/migration"
 python3 tests/package.py
 zig_bin="${ZIG:-$(command -v zig || true)}"
 if [[ -z "$zig_bin" ]]; then
  echo "Zig 0.14+ est requis pour la vérification croisée Linux. Définis ZIG=/chemin/vers/zig." >&2
  exit 2
 fi
 "$zig_bin" cc -target aarch64-macos.13.0 -fobjc-arc -fblocks -fobjc-exceptions -fexceptions -DT_CROSS -DTAUPE_SPARKLE=1 -c tests/mac.m -o "$testdir/sparkle.o"
fi
"$testdir/test"
"$testdir/migration" "$testdir"
python3 -m unittest discover -s tests -p 'test_*.py'
node tests/ui.cjs "$app/Contents/Resources/ui/index.html"
