#!/usr/bin/env bash
# Release details used by .github/workflows/build.yml.
#
#   release_info.sh version            version in pubspec.yaml, without the build number
#   release_info.sh notes              section of RELEASE_NOTES.md for that version
#   release_info.sh check <tag>        fails when tag, versions and notes do not match
#   release_info.sh feed <url> <dir>   update file for the app; <url> is where the
#                                      files in <dir> can be downloaded
set -euo pipefail
cd "$(dirname "$0")/.."

version() { awk '/^version:/ {sub(/\+.*/, "", $2); print $2; exit}' pubspec.yaml; }

notes() {
  awk -v version="$(version)" '
    /^## / {found = ($2 == version); next}
    found && (NF || text) {text = text $0 "\n"}
    END {sub(/\n+$/, "", text); print text}' RELEASE_NOTES.md
}

fail() { echo "::error title=Release::$1"; exit 1; }

check() {
  local version installer short
  version=$(version)
  installer=$(awk '/^inno_bundle:/ {found = 1} found && $1 == "version:" {print $2; exit}' pubspec.yaml)
  # The app compares only these words, so it would miss an update to beta2.
  [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta|rc))?$ ]] \
    || fail "The version in pubspec.yaml is $version. Use 1.2.3, or 1.2.3 with -alpha, -beta or -rc after it."
  # pubspec.yaml needs three numbers; the tag may leave out a final zero.
  short=${version/%.0/}
  short=${short/.0-/-}
  [ "$1" = "v$version" ] || [ "$1" = "v$short" ] \
    || fail "The tag is $1, but pubspec.yaml says $version. The tag has to be v$version."
  [ "$installer" = "${version%%-*}" ] || fail "The inno_bundle version in pubspec.yaml is $installer. It has to be ${version%%-*}."
  [ -n "$(notes)" ] || fail "RELEASE_NOTES.md has no text under \"## $version\"."
}

feed() {
  local base=$1 dir=$2
  link() {
    local file
    file=$(find "$dir" -maxdepth 1 -name "$1" -printf '%f\n' | head -n 1)
    [ -z "$file" ] || echo "$base/$file"
  }
  jq -n \
    --arg version "$(version)" \
    --arg notes "$(notes)" \
    --arg url "$(link 'AniVerse-Android-universal.apk')" \
    --arg arm64 "$(link 'AniVerse-Android-arm64-v8a.apk')" \
    --arg arm32 "$(link 'AniVerse-Android-armeabi-v7a.apk')" \
    --arg x86_64 "$(link 'AniVerse-Android-x86_64.apk')" \
    --arg windows "$(link 'AniVerse-*-Installer.exe')" \
    --arg macos "$(link '*.dmg')" \
    --arg linux "$(link '*.AppImage')" \
    --arg ios "$(link '*.ipa')" \
    '{version: $version, notes: $notes, url: $url,
      downloads: ({$arm64, $arm32, $x86_64, $windows, $macos, $linux, $ios}
        | with_entries(select(.value != "")))}'
}

case "${1:-}" in
  version) version ;;
  notes) notes ;;
  check) check "$2" ;;
  feed) feed "$2" "$3" ;;
  *) sed -n '2,9p' "$0"; exit 1 ;;
esac
