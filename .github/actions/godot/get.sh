#!/bin/bash
# Puts Godot $VERSION into ~/godot unless it is there, on a Mac with what an iPhone export needs, and says where it is.
set -euo pipefail
mkdir -p ~/godot && cd ~/godot
base=https://github.com/godotengine/godot/releases/download/$VERSION

fetch() {  # checks the sum before anything uses the file
  curl -fsSLO "$base/$1" && curl -fsSLO "$base/SHA512-SUMS.txt"
  grep " $1$" SHA512-SUMS.txt | shasum -a 512 -c -
}

if [ "$(uname)" = Darwin ]; then
  if [ ! -f ios.zip ]; then
    fetch "Godot_v${VERSION}_macos.universal.zip" && unzip -q "Godot_v${VERSION}_macos.universal.zip"
    fetch "Godot_v${VERSION}_export_templates.tpz" && unzip -q -j "Godot_v${VERSION}_export_templates.tpz" templates/ios.zip templates/version.txt
    rm ./*.tpz Godot_*.zip
  fi
  to="$HOME/Library/Application Support/Godot/export_templates/${VERSION/-/.}"
  mkdir -p "$to" && cp ios.zip version.txt "$to/"
  echo "GODOT=$HOME/godot/Godot.app/Contents/MacOS/Godot" >> "$GITHUB_ENV"
else
  if [ ! -x godot ]; then
    fetch "Godot_v${VERSION}_linux.x86_64.zip" && unzip -q "Godot_v${VERSION}_linux.x86_64.zip"
    mv "Godot_v${VERSION}_linux.x86_64" godot && rm Godot_*.zip
  fi
  echo "GODOT=$HOME/godot/godot" >> "$GITHUB_ENV"
fi
