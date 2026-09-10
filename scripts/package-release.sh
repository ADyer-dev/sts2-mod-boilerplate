#!/usr/bin/env bash
# builds a distributable copy of the mod without touching the live game folder:
#   dist/<ModId>-<version>.zip      extract into the game root; contains mods/<ModId>/{.dll,.json,.pck}
#   dist/workshop/<ModId>/          workspace for mega crit's ModUploader (content/, workshop.json, image.png, README.md)
# usage: scripts/package-release.sh [Configuration] [--include-symbols]
set -euo pipefail

configuration="Release"
include_symbols=0
for arg in "$@"; do
  case "$arg" in
    --include-symbols) include_symbols=1 ;;
    *) configuration="$arg" ;;
  esac
done

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"
csproj="$(ls ./*.csproj | head -1)"
mod_id="$(basename "$csproj" .csproj)"
manifest="$mod_id.json"

json_field() { python3 -c "import json,sys; v=json.load(open(sys.argv[1], encoding='utf-8-sig')).get(sys.argv[2], ''); print(v if not isinstance(v, (list, dict)) else json.dumps(v))" "$manifest" "$1"; }
name="$(json_field name)"; author="$(json_field author)"; version_raw="$(json_field version)"; description="$(json_field description)"
min_game="$(json_field min_game_version)"; has_dll="$(json_field has_dll)"; has_pck="$(json_field has_pck)"
version="${version_raw#v}"

dist="$repo_root/dist"; stage_mods="$dist/mods"; stage_mod="$stage_mods/$mod_id"
rm -rf "$stage_mod"; mkdir -p "$stage_mod"; : > "$dist/.gdignore"

dotnet publish "$csproj" -c "$configuration" -p:ModsPath="$stage_mods/" --nologo
[ "$include_symbols" -eq 1 ] || rm -f "$stage_mod"/*.pdb

# every payload the manifest promises must exist
[ "$has_dll" = "True" ] && [ ! -f "$stage_mod/$mod_id.dll" ] && { echo "manifest declares has_dll but $mod_id.dll is missing" >&2; exit 1; }
[ "$has_pck" = "True" ] && [ ! -f "$stage_mod/$mod_id.pck" ] && { echo "manifest declares has_pck but $mod_id.pck is missing" >&2; exit 1; }
[ -f "$stage_mod/$mod_id.json" ] || { echo "$mod_id.json missing from stage" >&2; exit 1; }

# zip for manual installation
zip_path="$dist/$mod_id-$version.zip"
rm -f "$zip_path"
cat > "$dist/README.txt" <<EOF
$name $version_raw by $author

Install: extract the 'mods' folder into your Slay the Spire 2 game root so you end up with
  <game>/mods/$mod_id/$mod_id.json  (Windows/Linux)
  SlayTheSpire2.app/Contents/MacOS/mods/$mod_id/  (macOS)
Requires: Slay the Spire 2 ${min_game}+ and the dependencies listed in $mod_id.json.
Enable or disable under Settings -> Mod Settings.
EOF
(cd "$dist" && zip -qr "$zip_path" mods README.txt)
rm -f "$dist/README.txt"

# steam workshop uploader workspace (https://github.com/megacrit/sts2-mod-uploader)
workshop="$dist/workshop/$mod_id"
rm -rf "$workshop"; mkdir -p "$workshop/content/$mod_id"
cp -R "$stage_mod/." "$workshop/content/$mod_id/"
python3 - "$manifest" "$workshop/workshop.json" <<'EOF'
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8-sig"))
# workshop dependencies are numeric steam workshop item ids, not manifest ids; unknown ones are left for the author
known = {"BaseLib": 3737335127}
ids = [d["id"] if isinstance(d, dict) else d for d in m.get("dependencies", [])]
deps = [known[i] for i in ids if i in known]
open(sys.argv[2] + ".unmapped", "w").write(", ".join(i for i in ids if i not in known))
json.dump({"title": m["name"], "description": m.get("description", ""), "visibility": "private",
           "changeNote": f"Version {m['version']}", "tags": [], "dependencies": deps, "contentDescriptors": []},
          open(sys.argv[2], "w", encoding="utf-8"), indent=2)
EOF
cp "$repo_root/$mod_id/mod_image.png" "$workshop/image.png"
cat > "$workshop/README.md" <<EOF
Workshop workspace for $name.
1. Review workshop.json (set visibility to public when ready; dependencies lists numeric workshop item ids of required mods).$(unmapped=$(cat "$workshop/workshop.json.unmapped"); rm -f "$workshop/workshop.json.unmapped"; [ -n "$unmapped" ] && printf '
   Add the workshop item ids for: %s (manifest ids cannot be used there).' "$unmapped")
2. Replace image.png with a preview under 1 MB if desired.
3. From the ModUploader folder run: ModUploader upload -w "$workshop"
Updates: rerun this script, then the same upload command; mod_id.txt keeps the workshop id.
EOF

echo "Package: $zip_path"
echo "Workshop workspace: $workshop"
