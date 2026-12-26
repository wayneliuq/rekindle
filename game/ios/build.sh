#!/bin/bash
# Compiles the plugins on a Mac: `build.sh` for iPhones, `build.sh simulator` for the simulator on Intel Macs.
set -euo pipefail
cd "$(dirname "$0")/plugins"
sdk=iphoneos; target=arm64-apple-ios16.0
if [ "${1:-}" = simulator ]; then sdk=iphonesimulator; target=x86_64-apple-ios16.0-simulator; fi
out=$(mktemp -d)
for name in cloud age store; do
  parts=("$out/$name.o")
  xcrun -sdk $sdk clang -target $target -fobjc-arc -O2 -Wall -Werror -c $name/$name.mm -o "$out/$name.o"
  if [ -f $name/$name.swift ]; then
    xcrun -sdk $sdk swiftc -target $target -swift-version 5 -O -parse-as-library -module-name Rekindle_$name -emit-object $name/$name.swift -o "$out/$name-swift.o"
    parts+=("$out/$name-swift.o")
  fi
  rm -f $name/lib$name.a
  xcrun -sdk $sdk ar rcs $name/lib$name.a "${parts[@]}"
done
