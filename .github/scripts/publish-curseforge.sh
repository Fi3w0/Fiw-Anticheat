#!/usr/bin/env bash
# Uploads the jars of one GitHub release to CurseForge with loader, Minecraft, environment and
# dependency tags. Uploaded file ids are recorded in curseforge-files.txt on that release, so a
# failed run can simply be repeated and only sends what is missing.
# usage: publish-curseforge.sh [version]   (default: the project version)
# Needs GH_TOKEN (or a gh login) and CURSEFORGE_TOKEN. DRY_RUN=true prints the metadata only.
set -euo pipefail
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"
cd "$REPO_ROOT"

API_BASE="${API_BASE:-https://minecraft.curseforge.com/api}"
DRY_RUN="${DRY_RUN:-false}"
RECORD_NAME="curseforge-files.txt"
VERSION="${1:-$(mod_version)}"
VERSION="${VERSION#v}"
TAG="v$VERSION"

if [ -z "$CURSEFORGE_PROJECT" ] && [ "$DRY_RUN" != true ]; then
  echo "::notice::CURSEFORGE_PROJECT is not set in .github/scripts/targets.sh; skipping CurseForge"
  exit 0
fi
if [ "$DRY_RUN" != true ]; then
  : "${CURSEFORGE_TOKEN:?CURSEFORGE_TOKEN is required to publish $TAG to CurseForge}"
fi

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
auth_file="$tmp_dir/auth-header"
(umask 077 && printf 'X-Api-Token: %s\n' "${CURSEFORGE_TOKEN:-}" > "$auth_file")

assets="$(gh release view "$TAG" --json assets --jq '.assets[].name')"
gh release download "$TAG" --pattern '*.jar' --dir "$tmp_dir/jars"
record="$tmp_dir/$RECORD_NAME"
if grep -qxF "$RECORD_NAME" <<< "$assets"; then
  gh release download "$TAG" --pattern "$RECORD_NAME" --dir "$tmp_dir"
else
  : > "$record"
fi
bash .github/scripts/release-notes.sh "$VERSION" "$tmp_dir/notes.md"

# Same rules as dependencies_for in publish-modrinth.sh, with CurseForge slugs. LuckPerms is left
# out: no CurseForge mod page for it could be confirmed, and the dependency is optional.
relations_for() {
  jq -n --arg loader "$1" --arg runtime "$KOTLIN_RUNTIME" '[
      if $loader == "fabric" then {slug:"fabric-api", type:"requiredDependency"} else empty end,
      if $loader == "fabric" and $runtime != "none" then {slug:"fabric-language-kotlin", type:"requiredDependency"} else empty end,
      if $loader != "fabric" and $runtime == "external" then {slug:"kotlin-for-forge", type:"requiredDependency"} else empty end
    ]'
}

for target in "${TARGETS[@]}"; do
  read -r module loader game_version <<< "$target"
  jar="$tmp_dir/jars/$(basename "$(jar_path "$module" "$VERSION")")"
  label="$(loader_label "$loader") $game_version"
  if [ ! -f "$jar" ]; then
    echo "::error::$(basename "$jar") is missing from GitHub release $TAG" >&2
    exit 1
  fi
  if grep -q "^$module " "$record"; then
    echo "CurseForge $VERSION ($label) already uploaded; skipping"
    continue
  fi

  metadata="$tmp_dir/$module.json"
  jq -n \
    --rawfile changelog "$tmp_dir/notes.md" \
    --arg name "$DISPLAY_NAME $VERSION ($label)" \
    --arg release_type "$RELEASE_TYPE" \
    --arg game_version "$game_version" \
    --arg loader "$(loader_label "$loader")" \
    --arg environment "$CURSEFORGE_ENVIRONMENT" \
    --argjson relations "$(relations_for "$loader")" \
    '{
      changelog: $changelog,
      changelogType: "markdown",
      displayName: $name,
      gameVersionNames: ([$game_version, $loader] + ($environment | split(" "))),
      releaseType: $release_type
    } + if ($relations | length) > 0 then {relations: {projects: $relations}} else {} end' > "$metadata"

  if [ "$DRY_RUN" = true ]; then
    jq -c --arg jar "$(basename "$jar")" '{jar: $jar} + del(.changelog)' "$metadata"
    continue
  fi

  echo "Uploading $VERSION ($label, $RELEASE_TYPE) to CurseForge"
  response="$tmp_dir/$module-response.json"
  http_code="$(curl -sS -o "$response" -w '%{http_code}' -X POST \
    "$API_BASE/projects/$CURSEFORGE_PROJECT/upload-file" \
    -H "@$auth_file" \
    -F "metadata=<$metadata" \
    -F "file=@$jar")"
  if [ "$http_code" -ge 300 ] || ! file_id="$(jq -er '.id' "$response")"; then
    echo "::error::CurseForge upload of $label failed with HTTP $http_code: $(cat "$response")" >&2
    exit 1
  fi
  echo "$module $file_id" >> "$record"
  gh release upload "$TAG" "$record" --clobber
done
