#!/bin/bash
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"
developer_dir="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
check_dir="${TMPDIR:-/tmp}/ShadowingVerification"
mkdir -p "$check_dir"
export CLANG_MODULE_CACHE_PATH="$check_dir/MacModuleCache"
export SWIFTPM_MODULECACHE_OVERRIDE="$CLANG_MODULE_CACHE_PATH"
test_frameworks="$developer_dir/Platforms/MacOSX.platform/Developer/Library/Frameworks"
test_libraries="$developer_dir/Platforms/MacOSX.platform/Developer/usr/lib"
test_private_frameworks="$developer_dir/Platforms/MacOSX.platform/Developer/Library/PrivateFrameworks"
shared_frameworks="$developer_dir/../SharedFrameworks"

# Explicit paths also support Macs whose selected developer directory is CommandLineTools.
swift build --build-tests --disable-sandbox \
    --scratch-path "$check_dir/Build" \
    --cache-path "$check_dir/Cache" \
    --config-path "$check_dir/Config" \
    --security-path "$check_dir/Security" \
    -Xswiftc -F -Xswiftc "$test_frameworks" \
    -Xswiftc -I -Xswiftc "$test_libraries" \
    -Xswiftc -L -Xswiftc "$test_libraries" \
    -Xlinker -rpath -Xlinker "$test_frameworks" \
    -Xlinker -rpath -Xlinker "$test_libraries" \
    -Xlinker -rpath -Xlinker "$test_private_frameworks" \
    -Xlinker -rpath -Xlinker "$shared_frameworks"

# Run XCTest directly so SwiftPM's CommandLineTools-based test discovery cannot skip it.
"$developer_dir/Platforms/MacOSX.platform/Developer/Library/Xcode/Agents/xctest" \
    "$check_dir/Build/debug/ShadowingCorePackageTests.xctest"

sources=()
while IFS= read -r source; do sources+=("$source"); done < <(find Shadowing -name '*.swift' -type f | sort)
"$developer_dir/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc" \
    -typecheck -warnings-as-errors -swift-version 5 \
    -target arm64-apple-ios17.0-simulator \
    -sdk "$developer_dir/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk" \
    -module-cache-path "$check_dir/iOSModuleCache" \
    "${sources[@]}"

plutil -lint Shadowing/Info.plist Shadowing.xcodeproj/project.pbxproj
printf 'Core tests, iOS source type checking, and project validation passed.\n'

