#!/usr/bin/env bash
# renames the boilerplate mod id everywhere it matters: manifest id, resource folder, root namespace,
# project/assembly name, the upper-case localization prefix and the display name.
# run once right after cloning, before adding content.
# usage: scripts/rename-mod.sh <NewId> [author] [OldId]
#   NewId: single PascalCase word, letters and digits, starting with a capital (e.g. MyCoolMod)
#   OldId: the id currently in use; defaults to BoilerplateMod
set -euo pipefail

new_id="${1:-}"
author="${2:-}"
old_id="${3:-BoilerplateMod}"
old_display="$(printf '%s' "$old_id" | perl -pe 's/([a-z0-9])([A-Z])/$1 $2/g')"

if [[ ! "$new_id" =~ ^[A-Z][A-Za-z0-9]*$ ]]; then
  echo "usage: $0 <NewId> [author]  (NewId must be a single PascalCase word)" >&2; exit 1
fi
[ "$new_id" = "$old_id" ] && { echo "NewId is already the current id." >&2; exit 1; }

# "MyCoolMod" -> "My Cool Mod"
new_display="$(printf '%s' "$new_id" | perl -pe 's/([a-z0-9])([A-Z])/$1 $2/g')"
old_upper="$(printf '%s' "$old_id" | tr '[:lower:]' '[:upper:]')"
new_upper="$(printf '%s' "$new_id" | tr '[:lower:]' '[:upper:]')"

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

# perl -pi is portable across gnu and bsd (macos) userlands, unlike sed -i
find . -type f \
  \( -name '*.cs' -o -name '*.csproj' -o -name '*.sln' -o -name '*.json' -o -name '*.props' -o -name '*.godot' \
     -o -name '*.cfg' -o -name '*.md' -o -name '*.ps1' -o -name '*.sh' -o -name '*.yml' -o -name '*.yaml' \
     -o -name '*.example' -o -name '.editorconfig' \) \
  -not -path './.git/*' -not -path './.godot/*' -not -path './bin/*' -not -path './obj/*' -not -path './dist/*' -not -path './publish/*' \
  -print0 | xargs -0 perl -pi -e "s/\Q$old_upper\E/$new_upper/g; s/\Q$old_id\E/$new_id/g; s/\Q$old_display\E/$new_display/g"

for f in "$old_id.csproj" "$old_id.json" "$old_id.sln"; do
  [ -f "$f" ] && mv "$f" "${f/$old_id/$new_id}"
done
[ -d "$old_id" ] && mv "$old_id" "$new_id"

if [ -n "$author" ]; then
  perl -pi -e "s/\"author\":\s*\"[^\"]*\"/\"author\": \"$author\"/" "$new_id.json"
fi

echo "Renamed $old_id -> $new_id."
echo "Next: remove the .godot folder if it exists, then run: dotnet build"
echo "Reminder: model ids and localization keys are now prefixed with ${new_upper}-"
