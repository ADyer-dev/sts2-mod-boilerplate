#!/usr/bin/env bash
# verifies every prerequisite for building and running this mod on linux or macos.
# prints one line per item; exits 1 when a required item is missing.
# usage: scripts/check-env.sh
set -u

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
missing=0

ok()       { printf '  [OK]       %-30s %s\n' "$1" "$2"; }
fail()     { printf '  [MISSING]  %-30s %s\n' "$1" "$2"; missing=1; }
optional() { printf '  [OPTIONAL] %-30s %s\n' "$1" "$2"; }

read_local_prop() {
  # local.props is optional; only a plain <Name>value</Name> element is understood here
  [ -f "$repo_root/local.props" ] || return 0
  sed -n "s/.*<$1>[[:space:]]*\([^<]*[^<[:space:]]\)[[:space:]]*<\/$1>.*/\1/p" "$repo_root/local.props" | head -1
}

# .net sdk
if sdk="$(dotnet --list-sdks 2>/dev/null | grep -E '^9\.' | tail -1)" && [ -n "$sdk" ]; then
  ok ".NET SDK 9.x" "$sdk"
else
  fail ".NET SDK 9.x" "install from https://dotnet.microsoft.com/download/dotnet/9.0"
fi

# game install
game_path="$(read_local_prop Sts2Path)"
if [ -z "$game_path" ]; then
  for c in "$HOME/.local/share/Steam/steamapps/common/Slay the Spire 2" \
           "$HOME/.steam/steam/steamapps/common/Slay the Spire 2" \
           "$HOME/Library/Application Support/Steam/steamapps/common/Slay the Spire 2"; do
    [ -f "$c/release_info.json" ] && game_path="$c" && break
    [ -f "$c/SlayTheSpire2.app/Contents/Resources/release_info.json" ] && game_path="$c" && break
  done
fi

data_dir=""
if [ -n "$game_path" ]; then
  for d in "$game_path/data_sts2_linuxbsd_x86_64" \
           "$game_path/SlayTheSpire2.app/Contents/Resources/data_sts2_macos_arm64" \
           "$game_path/SlayTheSpire2.app/Contents/Resources/data_sts2_macos_x86_64"; do
    [ -f "$d/sts2.dll" ] && data_dir="$d" && break
  done
fi

if [ -n "$data_dir" ]; then
  info="$game_path/release_info.json"
  [ -f "$info" ] || info="$game_path/SlayTheSpire2.app/Contents/Resources/release_info.json"
  version="$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$info" 2>/dev/null | head -1)"
  ok "Slay the Spire 2" "${version:-unknown version} at $game_path"
else
  fail "Slay the Spire 2" "not found; set Sts2Path in local.props"
fi

# mods folder
if [ -n "$data_dir" ]; then
  mods_path="$(read_local_prop ModsPath)"
  if [ -z "$mods_path" ]; then
    case "$data_dir" in
      *macos*) mods_path="$game_path/SlayTheSpire2.app/Contents/MacOS/mods" ;;
      *)       mods_path="$game_path/mods" ;;
    esac
  fi
  if [ -d "$mods_path" ]; then ok "mods folder" "$mods_path"; else optional "mods folder" "$mods_path (created on first build)"; fi
fi

# baselib: workshop item 3737335127, or a manual copy in mods/BaseLib
baselib=""
if [ -n "$game_path" ]; then
  library="$(cd "$game_path/../.." 2>/dev/null && pwd)"
  for c in "$library/workshop/content/2868840/3737335127/BaseLib/BaseLib.json" "${mods_path:-/nonexistent}/BaseLib/BaseLib.json"; do
    [ -f "$c" ] && baselib="$c" && break
  done
fi
if [ -n "$baselib" ]; then
  ok "BaseLib (runtime dependency)" "$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$baselib" | head -1) at $baselib"
else
  fail "BaseLib (runtime dependency)" "subscribe on Steam Workshop (id 3737335127) or copy the release into <mods>/BaseLib"
fi

# megadot: local.props, env var, then the defaults used by Directory.Build.props
godot="$(read_local_prop GodotPath)"
[ -z "$godot" ] && godot="${GodotPath:-}"
if [ -z "$godot" ]; then
  case "$(uname -s)" in
    Darwin*) godot="$HOME/Applications/MegaDot.app/Contents/MacOS/Godot" ;;
    *)       godot="$HOME/.local/share/megadot/MegaDot_v4.5.1-stable_mono_linux.x86_64" ;;
  esac
fi
if [ -x "$godot" ]; then
  ok "MegaDot 4.5.1" "$("$godot" --version 2>/dev/null | head -1) at $godot"
else
  optional "MegaDot 4.5.1" "$godot (needed only for dotnet publish; download from https://megadot.megacrit.com)"
fi

if [ "$missing" -ne 0 ]; then
  echo "Missing required prerequisites."; exit 1
fi
echo "All required prerequisites found. Run: dotnet build"
