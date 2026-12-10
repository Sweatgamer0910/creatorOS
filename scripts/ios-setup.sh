#!/usr/bin/env bash
# One-time iOS shell setup. Run from your Mac's Terminal (not through Claude):
#   cd "<repo root>" && bash scripts/ios-setup.sh
# Needs Xcode, Node 22+ and pnpm. Costs nothing and needs no Apple account.
set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> Checking tools"
xcodebuild -version
node -v
pnpm -v

echo "==> Installing Capacitor"
pnpm add @capacitor/core @capacitor/ios
pnpm add -D @capacitor/cli

if [ ! -d ios ]; then
  echo "==> Creating the iOS project"
  npx cap add ios
else
  echo "==> ios/ already exists, skipping 'cap add ios'"
fi

echo "==> Making the app iPhone-only (no iPad screenshots needed)"
PBX="ios/App/App.xcodeproj/project.pbxproj"
if grep -q 'TARGETED_DEVICE_FAMILY = "1,2"' "$PBX"; then
  sed -i '' 's/TARGETED_DEVICE_FAMILY = "1,2"/TARGETED_DEVICE_FAMILY = 1/' "$PBX"
fi
grep -n "TARGETED_DEVICE_FAMILY" "$PBX" || true

echo "==> Syncing the bundled shell into the iOS project"
npx cap sync ios

echo "==> Opening Xcode"
npx cap open ios

echo
echo "Done. In Xcode: pick an iPhone simulator at the top and press Run."
