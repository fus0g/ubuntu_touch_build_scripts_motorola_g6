#!/bin/bash
# Fetch Halium 11 and the device sources.  usage: sync.sh <halium-tree-dir>
set -e
T=${1:?usage: sync.sh <halium-tree-dir>}
REPO_DIR=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$T" && cd "$T"
repo init -u https://github.com/Halium/android -b halium-11.0 --depth=1 --no-clone-bundle </dev/null
repo sync -c -j8 --no-tags --no-clone-bundle --optimized-fetch --force-sync

get() { [ -d "$2/.git" ] || git clone -b "$3" "$1" "$2"; }
get https://github.com/fus0g/android_kernel_motorola_sdm450.git kernel/motorola/sdm450 halium-11.0
get https://github.com/fus0g/android_device_motorola_ali.git     device/motorola/ali    halium-11.0
get https://github.com/Kizashi-Devices/android_vendor_motorola_ali.git            vendor/motorola/ali            relay
get https://github.com/Kizashi-Devices/android_vendor_motorola_msm8953-common.git vendor/motorola/msm8953-common relay
get https://github.com/LineageOS/android_system_qcom.git system/qcom lineage-18.1

# Halium's own patches, then ours
hybris-patches/apply-patches.sh --mb
git -C art               am "$REPO_DIR"/patches/art/*.patch
git -C frameworks/native am "$REPO_DIR"/patches/frameworks_native/*.patch
git -C system/core       am "$REPO_DIR"/patches/system_core/*.patch

# chromium webview is stored in git-lfs; fetch it if only the pointer is present
W=external/chromium-webview/prebuilt/arm64/webview.apk
head -c 40 "$W" | grep -q git-lfs && echo "NOTE: $W is an LFS pointer, download the real APK before building"
echo "done"
