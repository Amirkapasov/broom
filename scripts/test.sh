#!/bin/bash
# Runs the test suite. With only the Command Line Tools installed (no Xcode), SwiftPM doesn't find
# Swift Testing on its own, so point it at the copy that ships inside the Command Line Tools.
set -euo pipefail
cd "$(dirname "$0")/.."
CLT=/Library/Developer/CommandLineTools/Library/Developer
if [[ "$(xcode-select -p)" == /Library/Developer/CommandLineTools* && -d "$CLT/Frameworks/Testing.framework" ]]; then
  F="$CLT/Frameworks"; L="$CLT/usr/lib"
  exec swift test -Xswiftc -F -Xswiftc "$F" -Xlinker -F -Xlinker "$F" \
    -Xlinker -rpath -Xlinker "$F" -Xlinker -rpath -Xlinker "$L" "$@"
fi
exec swift test "$@"
