#!/bin/sh
# Prod (Debug + Release) không được chứa symbol nào của debug tool (docs/debugtool.md §1).
# Dev Debug phải có (để chắc lệnh đếm không sai).
set -e
count() {
  B="build/DerivedData/Build/Products/$1-iphonesimulator/PokePoke.app"; n=0
  for f in "$B/PokePoke" "$B/PokePoke.debug.dylib"; do
    [ -f "$f" ] && n=$((n + $(nm "$f" 2>/dev/null | grep -c "LoggingTransport\|BugViewController\|DebugMenuView\|DebugText\|BugPlacement\|StorageInspector\|DebugNotifications" || true)))
  done
  echo "$n"
}
dev=$(count "Dev Debug"); prod_debug=$(count "Prod Debug"); prod_release=$(count "Prod Release")
echo "debugtool symbols: Dev Debug=$dev, Prod Debug=$prod_debug, Prod Release=$prod_release"
[ "$dev" -gt 0 ] || { echo "Dev Debug không có debug tool?"; exit 1; }
[ "$prod_debug" -eq 0 ] && [ "$prod_release" -eq 0 ] || { echo "Prod chứa code debug tool!"; exit 1; }
