#!/bin/bash
# Compiles cloud.mm on a Mac: `build.sh` for iPhones, `build.sh simulator` for the simulator on Intel Macs.
set -euo pipefail
cd "$(dirname "$0")"
sdk=iphoneos; target=arm64-apple-ios16.0
if [ "${1:-}" = simulator ]; then sdk=iphonesimulator; target=x86_64-apple-ios16.0-simulator; fi
out=$(mktemp -d)
xcrun -sdk $sdk clang -target $target -fobjc-arc -O2 -Wall -Werror -c cloud.mm -o "$out/cloud.o"
rm -f libcloud.a
xcrun -sdk $sdk ar rcs libcloud.a "$out/cloud.o"
