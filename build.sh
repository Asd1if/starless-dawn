#!/usr/bin/env bash
# Builds the game into dist/.
#   ./build.sh                    everything
#   ./build.sh windows android    only the listed platforms (windows, linux, android)
# Needs Godot 4.8 with its export templates. See "Building" in README.md.
cd "$(dirname "$0")" || exit 1
WIN=; case "$(uname -s)" in MINGW*|MSYS*) WIN=1;; esac
R=$PWD; [ -n "$WIN" ] && R=$(cygpath -m "$PWD")

G=${GODOT:-}
[ -z "$G" ] && [ -n "$WIN" ] && [ -f tools/Godot_v4.8-stable_win64_console.exe ] && G=tools/Godot_v4.8-stable_win64_console.exe
[ -z "$G" ] && G=$(command -v godot || command -v godot4)
[ -n "$G" ] || { echo "Godot not found. Set GODOT=/path/to/godot"; exit 1; }

# optional private Godot settings, so the build does not touch your editor
[ -n "$WIN" ] && [ -d tools/gdcfg ] && export APPDATA="$R/tools/gdcfg"
if [ -f tools/android-key/release.keystore ]; then
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$R/tools/android-key/release.keystore" GODOT_ANDROID_KEYSTORE_RELEASE_USER=dom4
  GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(cat tools/android-key/pass.txt); export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
fi

mkdir -p dist; touch dist/.gdignore; BAD=0
"$G" --headless --path . --import > dist/import.log 2>&1

export_game() {
  rm -f "dist/$2"
  "$G" --headless --path . --export-release "$1" "$R/dist/$2" > "dist/$1.log" 2>&1
  if [ -s "dist/$2" ]; then echo "$1: dist/$2"; else echo "$1: FAILED, see dist/$1.log"; BAD=1; fi
}

for p in ${*:-windows linux android}; do case $p in
  windows) export_game Windows StarlessDawn.exe;;
  android)
    if [ -z "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" ]; then echo "Android: skipped, no signing key"; continue; fi
    export_game Android StarlessDawn.apk; rm -f dist/*.idsig;;
  linux)
    export_game Linux StarlessDawn.x86_64
    if [ -n "$WIN" ]; then MSYS_NO_PATHCONV=1 wsl.exe -- bash "$(MSYS_NO_PATHCONV=1 wsl.exe -- wslpath -a "$R" | tr -d '\0\r')/tools/linux/package.sh"
    else bash tools/linux/package.sh; fi || { echo "Linux: packaging FAILED"; BAD=1; };;
  *) echo "Unknown platform: $p"; BAD=1;;
esac; done
exit $BAD
