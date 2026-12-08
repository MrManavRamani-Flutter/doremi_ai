#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PUBSPEC="$ROOT_DIR/doremi_flutter/pubspec.yaml"

VERSION_LINE=$(grep '^version:' "$PUBSPEC" | head -n1 | awk '{print $2}')
SEMVER="${VERSION_LINE%%+*}"
BUILD="${VERSION_LINE##*+}"
TAG="v${SEMVER}-b${BUILD}"

echo "Current version: $SEMVER (Build $BUILD) -> Tag: $TAG"

cd "$ROOT_DIR/doremi_flutter"
flutter test

cd "$ROOT_DIR"
git add -A
if ! git diff --cached --quiet; then
  git commit -m "chore(release): RoyalPixel 36 v${SEMVER} (Build ${BUILD})"
fi

if ! git rev-parse "$TAG" >/dev/null 2>&1; then
  git tag "$TAG"
fi

echo "Pushing main and tag $TAG to origin..."
git push origin main
git push origin "$TAG"
echo "Done! GitHub Actions CI/CD and Release triggered for $TAG."

