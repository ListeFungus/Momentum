#!/usr/bin/env bash
set -euo pipefail

export MOMENTUM_PREVIEW=true
flags=(--target-platform=android-arm64)
if [[ "${MOMENTUM_SPARK:-}" == true ]]; then
  : "${PREVIEW_KEYSTORE:?Preview signing key required}"
  : "${PREVIEW_STORE_PASSWORD:?Preview signing password required}"
  flags+=(--dart-define=MOMENTUM_SPARK=true)
  number=$((100000 + $(git rev-list --first-parent --count HEAD)))
  flutter build apk --release --no-pub "${flags[@]}" --build-number="$number"
  exit
fi
if [[ -z "${SHOREBIRD_TOKEN:-}" ]]; then
  flutter build apk --release --no-pub "${flags[@]}" --build-number="$(git rev-list --count --first-parent HEAD)"
  echo "full=true" >> "$GITHUB_OUTPUT"
  exit
fi

# Use a dedicated app. Abort on ambiguous names instead of patching another app.
name='ListeFungus/Momentum Android Preview'
# The first CLI invocation may print Flutter setup notices before its JSON.
shorebird_json() {
  shorebird "$@" --json | sed -n '/^[[:space:]]*{/,$p' | jq -ces '
    if length == 1 and (.[0].data | type) == "object" then .[0]
    else error("Expected one Shorebird response with data") end'
}

apps=$(shorebird_json apps list)
id=$(jq -er --arg name "$name" '
  [.data.apps[] | select(.display_name == $name) | .app_id]
  | if length == 1 then .[0] elif length == 0 then "" else error("duplicate preview apps") end' <<< "$apps")
if [[ -z "$id" ]]; then
  # Shorebird inspects Gradle before Flutter's first Android build on this runner.
  flutter precache --android
  cp -Rn "$FLUTTER_ROOT/bin/cache/artifacts/gradle_wrapper/." android/
  chmod +x android/gradlew
  shorebird init --display-name "$name"
else
  printf 'app_id: %s\n' "$id" > shorebird.yaml
  sed -i '/^  uses-material-design:/a\  assets:\n    - shorebird.yaml' pubspec.yaml
fi

# A native/dependency/asset change requires a new base APK. Flutter-only
# commits keep the same release version and produce patches for installed apps.
native_commit=$(git log --first-parent -1 --format=%H -- android assets pubspec.yaml pubspec.lock tool/preview .github/workflows/mobile-preview.yml)
number=$((100000 + $(git rev-list --first-parent --count "$native_commit")))
version="1.0.0+${number}"
releases=$(shorebird_json releases list --platform android)
if jq -e --arg version "$version" 'any(.data.releases[]; .version == $version and .platforms.android.status == "active")' <<< "$releases" >/dev/null; then
  shorebird patch android --release-version="$version" "${flags[@]}" -- --build-name=1.0.0 --build-number="$number"
  echo 'Dart-Patch bereit.' >> "$GITHUB_STEP_SUMMARY"
else
  shorebird release android --artifact apk --flutter-version=3.29.3 "${flags[@]}" -- --build-name=1.0.0 --build-number="$number"
  echo "full=true" >> "$GITHUB_OUTPUT"
fi
