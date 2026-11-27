#!/bin/bash
# Build the Halium Android images (Ubuntu 22.04 environment).  usage: build.sh <halium-tree-dir> [make targets]
set -e
T=${1:?usage: build.sh <halium-tree-dir> [targets]}; shift
cd "$T"
export LC_ALL=C ALLOW_MISSING_DEPENDENCIES=true
source build/envsetup.sh
lunch halium_ali-userdebug
mka ${@:-systemimage vendorimage} -j${JOBS:-8}
