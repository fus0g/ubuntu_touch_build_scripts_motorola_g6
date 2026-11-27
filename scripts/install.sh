#!/bin/bash
# Install Ubuntu Touch (Halium 11) on the Moto G6 "ali" from TWRP, over adb.
#
# usage: install.sh [image-dir]
# Run on the PC with the phone in TWRP and /data ALREADY formatted as ext4
# (TWRP: Wipe -> Advanced Wipe -> Data -> Repair or Change File System -> EXT4).
# Writes: boot partition, vendor partition, /data/rootfs.img, /data/system.img.
# Android 13 will no longer boot afterwards (reflash the LineageOS zip to go back).
set -e
cd "${1:-.}"   # directory holding the images

BOOT_IMG=${BOOT_IMG:-halium-boot-ali.img}
VENDOR_IMG=vendor.raw.img
SYSTEM_IMG=android-rootfs.img
ROOTFS_IMG=rootfs.img
BYNAME=/dev/block/bootdevice/by-name

for f in $BOOT_IMG $VENDOR_IMG $SYSTEM_IMG $ROOTFS_IMG; do
  [ -f "$f" ] || { echo "missing $f"; exit 1; }
done

sh() { adb shell "$@"; }

echo "== checking the phone"
state=$(adb get-state 2>&1) || true
[ "$state" = "recovery" ] || { echo "phone is not in recovery (state: $state)"; exit 1; }
dev=$(sh 'getprop ro.product.device' | tr -d '\r')
echo "device: $dev"
case "$dev" in ali*) ;; *) echo "this is not a Moto G6 (ali); refusing"; exit 1;; esac

for p in boot vendor userdata; do
  sh "[ -e $BYNAME/$p ]" || { echo "partition $p not found"; exit 1; }
done

echo "== /data must be ext4"
sh 'mount /data 2>/dev/null; true'
fstype=$(sh "grep ' /data ' /proc/mounts | awk '{print \$3}' | head -1" | tr -d '\r')
echo "/data filesystem: $fstype"
[ "$fstype" = "ext4" ] || { echo "format /data as EXT4 in TWRP first"; exit 1; }
free_kb=$(sh "df -k /data | tail -1 | awk '{print \$4}'" | tr -d '\r')
need_kb=$(( ($(stat -c %s $SYSTEM_IMG) + $(stat -c %s $ROOTFS_IMG)) / 1024 + 524288 ))
echo "free on /data: ${free_kb} KB, needed: ${need_kb} KB"
[ "$free_kb" -gt "$need_kb" ] || { echo "not enough space on /data"; exit 1; }

echo "== partition sizes"
for pair in "boot:$BOOT_IMG" "vendor:$VENDOR_IMG"; do
  p=${pair%%:*}; f=${pair##*:}
  psz=$(sh "blockdev --getsize64 $BYNAME/$p" | tr -d '\r')
  fsz=$(stat -c %s "$f")
  echo "$p partition: $psz bytes, image: $fsz bytes"
  [ "$fsz" -le "$psz" ] || { echo "$f does not fit in $p"; exit 1; }
done

echo "== writing boot and vendor"
adb push $BOOT_IMG /tmp/ut_boot.img >/dev/null
adb push $VENDOR_IMG /tmp/ut_vendor.img >/dev/null
sh "dd if=/tmp/ut_boot.img of=$BYNAME/boot bs=1048576 && sync"
sh "dd if=/tmp/ut_vendor.img of=$BYNAME/vendor bs=1048576 && sync"
bsz=$(stat -c %s $BOOT_IMG); vsz=$(stat -c %s $VENDOR_IMG)
want_b=$(sha256sum $BOOT_IMG | cut -c1-64);   got_b=$(sh "head -c $bsz $BYNAME/boot | sha256sum" | cut -c1-64)
want_v=$(sha256sum $VENDOR_IMG | cut -c1-64); got_v=$(sh "head -c $vsz $BYNAME/vendor | sha256sum" | cut -c1-64)
[ "$want_b" = "$got_b" ] && echo "boot verified" || { echo "BOOT VERIFY FAILED"; exit 1; }
[ "$want_v" = "$got_v" ] && echo "vendor verified" || { echo "VENDOR VERIFY FAILED"; exit 1; }

echo "== copying android-rootfs.img and rootfs.img to /data (this takes a few minutes)"
adb push $SYSTEM_IMG /data/android-rootfs.img   # system-as-root image: the initramfs wants this name
adb push $ROOTFS_IMG /data/rootfs.img
sh "sync"
echo "== verifying sizes on the phone"
for f in android-rootfs rootfs; do
  want=$(stat -c %s $( [ $f = android-rootfs ] && echo $SYSTEM_IMG || echo $ROOTFS_IMG ))
  got=$(sh "stat -c %s /data/$f.img" | tr -d '\r')
  [ "$want" = "$got" ] && echo "$f.img ok ($got bytes)" || { echo "$f.img SIZE MISMATCH"; exit 1; }
done
echo "== done: reboot the phone from TWRP (Reboot -> System)"
