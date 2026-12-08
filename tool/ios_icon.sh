#!/bin/sh
# Puts the MEDS icon and launch tile into the generated ios/ folder.
# macOS only (uses sips). Run from the repo root after `flutter create --platforms=ios`.
set -eu
assets=ios/Runner/Assets.xcassets

for f in "$assets"/AppIcon.appiconset/*.png; do
  px=$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')
  sips -z "$px" "$px" docs/design/brand/ios-icon-1024.png --out "$f" >/dev/null
done

for scale in 1 2 3; do
  name=LaunchImage.png
  [ "$scale" = 1 ] || name="LaunchImage@${scale}x.png"
  [ -f "$assets/LaunchImage.imageset/$name" ] # fail if the template renames it
  sips -z $((88 * scale)) $((88 * scale)) docs/design/brand/ios-launch-tile.png \
    --out "$assets/LaunchImage.imageset/$name" >/dev/null
done

# The background the opening animation starts on (#F5F7FA).
storyboard=ios/Runner/Base.lproj/LaunchScreen.storyboard
sed -i '' 's/red="1" green="1" blue="1"/red="0.9608" green="0.9686" blue="0.9804"/' "$storyboard"
grep -q 'red="0.9608"' "$storyboard"
echo "MEDS icon and launch screen applied"
