#!/bin/bash
# Runs tests side by side, each with its own save folder, and says how long each took. Without names it runs everything.
#   game/tests/run.sh [-j how many at once] [-t seconds each may take] [-b, for the ways a broken test must fail] burn.gd "soak.gd -- 60000 1" ...
# A test passes when it ends with 0, ends its count with "0 WRONG", and no script broke. GODOT is the program to use.
cd "$(dirname "$0")/.." || exit 1
jobs=2; most=600; broken=
while getopts j:t:b o; do case $o in j) jobs=$OPTARG;; t) most=$OPTARG;; b) broken=1;; *) exit 2;; esac; done
shift $((OPTIND - 1))
export GODOT=${GODOT:-$HOME/godot/godot} most logs=${LOGS:-/tmp/rekindle-tests}
mkdir -p "$logs"
[ $# = 0 ] && [ $broken ] && set -- wrong error script stops hangs empty
[ $# = 0 ] && [ -z $broken ] && set -- taps.gd feel.gd frames.gd decks.gd packs.gd guide.gd pace.gd store.gd cloud.gd tester.gd menus.gd powers.gd questions.gd saves.gd battle.gd coming_row.gd pictures.gd rune_page.gd "soak.gd -- 60000 1" "soak.gd -- 60000 2" \
  words.gd design.gd battle_rules.gd coming.gd siege.gd clocks.gd bosses.gd status.gd burn.gd evolve.gd bargains.gd frost.gd fusion.gd epics.gd imbue.gd missions.gd powerhouses.gd cards.gd gifts.gd moved.gd wilds.gd shown.gd play.gd promises.gd runes.gd "runes.gd -- endless 0" "runes.gd -- endless 1" "runes.gd -- endless 2" "runes.gd -- endless 3" "omens.gd -- cases" "omens.gd -- castles 0 1" maths.gd career.gd
one() {
  read -ra words <<< "$1"
  log=$logs/${1//[ \/]/_}.txt; at=$SECONDS
  timeout "$most" "$GODOT" --headless --path . --resolution 1179x2556 --fixed-fps 20 -s "tests/${words[0]}" "${words[@]:1}" > "$log" 2>&1
  code=$?
  last=$(grep "WRONG" "$log" | tail -1)
  if [ $code = 0 ] && [[ $last == *" 0 WRONG"* ]] && ! grep -qE "SCRIPT ERROR|Parse Error" "$log"; then echo "PASS $(printf %4d $((SECONDS - at)))s  $last"; return; fi
  [ $code = 124 ] && last="stopped after $most seconds"
  echo "FAIL $(printf %4d $((SECONDS - at)))s  $1: ${last:-stopped before its last line} ($log)"
  grep -E "WRONG|ERROR|^ +at:" "$log" | head -30
  return 1
}
export -f one
if [ $broken ]; then
  for how in "$@"; do one "broken.gd -- $how" > /dev/null && { echo "FAIL a broken test passes: $how"; exit 1; }; done
  echo "PASS  every broken test fails: $*"; exit 0
fi
printf '%s\n' "$@" | xargs -d '\n' -P "$jobs" -I{} bash -c 'one "$1"' _ {}
