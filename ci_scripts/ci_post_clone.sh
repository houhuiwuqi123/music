#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
project=MusicPlayer.xcodeproj
scheme="$project/xcshareddata/xcschemes/AURU MUSIC.xcscheme"
test -f "$scheme"
plutil -lint "$project/project.pbxproj" "AURU MUSIC/Info.plist" "AURU MUSIC/PrivacyInfo.xcprivacy" "AURU MUSIC"/*.lproj/InfoPlist.strings
if grep -Eq 'WebRTC|CandyReliableTransfer.swift in Sources|CandyPreviewPlayer.swift in Sources' "$project/project.pbxproj"; then
    echo "error: The iOS store target must exclude Plaza file transfers." >&2
    exit 1
fi
if grep -Eq 'static let accessSecret[[:space:]]*=' "AURU MUSIC/Views/SupportAndRecognitionViews.swift"; then
    echo "error: Remove client-side recognition credentials before distribution." >&2
    exit 1
fi
if [ "${CI_XCODEBUILD_ACTION:-}" = archive ]; then
    sdk=$(xcrun --sdk iphoneos --show-sdk-version)
    if [ "${sdk%%.*}" -lt 26 ]; then
        echo "error: Select Xcode 26 or later with the iOS 26 SDK or later." >&2
        exit 1
    fi
fi
