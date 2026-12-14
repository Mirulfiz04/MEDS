#!/bin/sh
# Adds the permission text iOS needs to the generated ios/ folder (without it the app is
# closed as soon as it opens the camera or microphone).
# macOS only (uses plutil). Run from the repo root after `flutter create --platforms=ios`.
set -eu
plist=ios/Runner/Info.plist

add() { plutil -replace "$1" -string "$2" "$plist"; }
add NSCameraUsageDescription "MEDS uses the camera to read facial expressions during a session."
add NSMicrophoneUsageDescription "MEDS uses the microphone for the voice check-in."
add NSPhotoLibraryUsageDescription "MEDS opens your photos so you can choose a profile picture."
add NSBluetoothAlwaysUsageDescription "MEDS uses Bluetooth to read your heart rate sensor."
add NSLocalNetworkUsageDescription "MEDS connects to your heart rate sensor on the local Wi-Fi network."

# Portrait only; iPad ignores the list unless the app also requires full screen.
portrait='["UIInterfaceOrientationPortrait"]'
plutil -replace UISupportedInterfaceOrientations -json "$portrait" "$plist"
plutil -replace 'UISupportedInterfaceOrientations~ipad' -json "$portrait" "$plist"
plutil -replace UIRequiresFullScreen -bool true "$plist"

# permission_handler compiles each permission out unless its flag is set; the app asks it for the camera.
perl -pi -e 's/^(\s*)flutter_additional_ios_build_settings\(target\)\n/$&$1target.build_configurations.each do |config|\n$1  config.build_settings["GCC_PREPROCESSOR_DEFINITIONS"] = ["\$(inherited)", "PERMISSION_CAMERA=1"]\n$1end\n/' ios/Podfile
grep -q PERMISSION_CAMERA=1 ios/Podfile # fail if the template changes
plutil -lint "$plist"
echo "iOS permission text and camera flag added"
