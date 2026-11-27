#!/bin/bash
# Pack the Halium boot image.  usage: make-bootimg.sh <halium-tree-dir> <out.img>
# Needs the Halium initramfs initrd.img-touch-arm64 from
# https://github.com/halium/initramfs-tools-halium/releases (tag: continuous) next to the output.
set -e
T=${1:?}; OUT=${2:?}
RAMDISK=$(dirname "$OUT")/initrd.img-touch-arm64
[ -f "$RAMDISK" ] || curl -fL -o "$RAMDISK" \
  https://github.com/halium/initramfs-tools-halium/releases/download/continuous/initrd.img-touch-arm64
CMDLINE="console=ttyHSL0,115200,n8 androidboot.console=ttyHSL0 androidboot.hardware=qcom user_debug=30 msm_rtb.filter=0x237 ehci-hcd.park=3 lpm_levels.sleep_disabled=1 androidboot.bootdevice=7824900.sdhci loop.max_part=7 sched_enable_hmp=1 sched_enable_power_aware=1 app_setting.use_32bit_app_setting=1 androidboot.usbconfigfs=true androidboot.usbcontroller=7000000.dwc3 androidboot.selinux=permissive"
python3 "$T"/system/tools/mkbootimg/mkbootimg.py \
  --kernel "$T"/out/target/product/ali/obj/KERNEL_OBJ/arch/arm64/boot/Image.gz-dtb \
  --ramdisk "$RAMDISK" --base 0x80000000 --kernel_offset 0x00008000 \
  --ramdisk_offset 0x01000000 --tags_offset 0x00000100 --pagesize 2048 \
  --os_version 11.0.0 --os_patch_level 2022-12 --header_version 0 \
  --cmdline "$CMDLINE" -o "$OUT"
ls -l "$OUT"
