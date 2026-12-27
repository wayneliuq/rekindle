#!/bin/bash
# Prints small copies of pictures into the log, for tools that can read logs but not download artifacts. On a Mac:
#   tools/gallery/print.sh <name> <file> [<name> <file> ...]
set -e
small=$(mktemp -d)/small.jpg
while [ $# -gt 1 ]; do
  sips -s format jpeg -s formatOptions 60 -Z 1100 "$2" --out "$small" > /dev/null
  echo "PICTURE $1"; base64 -b 2000 -i "$small"; echo "END"
  shift 2
done
