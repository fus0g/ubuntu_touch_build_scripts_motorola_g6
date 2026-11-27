#!/bin/bash
# Apply the device fix-ups to freshly built images (no root needed, uses debugfs).
# usage: prepare-images.sh <system.raw.img> <rootfs.img> <out-dir>
#   system.raw.img  Halium system image converted with simg2img (system-as-root)
#   rootfs.img      ext4 image of the Ubuntu Touch rootfs tarball, e.g.
#                   podman unshare sh -c 'mkdir r && tar --numeric-owner -xpf rootfs.tar -C r && mke2fs -t ext4 -d r rootfs.img 4G'
set -e
SYS=${1:?}; ROOT=${2:?}; OUT=${3:?}
REPO_DIR=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$OUT"
cp --sparse=always "$SYS" "$OUT/android-rootfs.img"
cp --sparse=always "$ROOT" "$OUT/rootfs.img"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

put() { # image source destination mode
  debugfs -w -R "rm $3" "$1" >/dev/null 2>&1 || true
  debugfs -w -R "write $2 $3" "$1" >/dev/null 2>&1
  debugfs -w -R "set_inode_field $3 mode 010$4" "$1" >/dev/null 2>&1
  debugfs -w -R "set_inode_field $3 uid 0" "$1" >/dev/null 2>&1
  debugfs -w -R "set_inode_field $3 gid 0" "$1" >/dev/null 2>&1
}
link() { # image linkpath target
  debugfs -w -R "rm $2" "$1" >/dev/null 2>&1 || true
  debugfs -w -R "symlink $2 $3" "$1" >/dev/null 2>&1
}

# Android side: SurfaceFlinger and zygote must not run in the Ubuntu Touch container
I="$OUT/android-rootfs.img"
for f in /system/etc/init/surfaceflinger.rc /system/etc/init/hw/init.zygote64_32.rc /system/etc/init/hw/init.zygote32.rc; do
  debugfs -R "cat $f" "$I" 2>/dev/null > "$TMP/rc"
  sed -i -E 's#^(service (surfaceflinger|zygote[_a-z]*) /system/bin/(surfaceflinger|app_process[0-9]*))( |$)#\1_HYBRIS_DISABLED\4#' "$TMP/rc"
  put "$I" "$TMP/rc" "$f" 0644
done

# Ubuntu side: udev permissions, boot fix-ups, no bluebinder (it crash-loops)
R="$OUT/rootfs.img"
put "$R" "$REPO_DIR/overlay/70-android.rules"   /etc/udev/rules.d/70-android.rules 0644
put "$R" "$REPO_DIR/overlay/71-ali-torch.rules" /etc/udev/rules.d/71-ali-torch.rules 0644
put "$R" "$REPO_DIR/overlay/ali-fixups.sh"      /etc/systemd/system/ali-fixups.sh 0755
put "$R" "$REPO_DIR/overlay/ali-fixups.service" /etc/systemd/system/ali-fixups.service 0644
put "$R" "$REPO_DIR/overlay/ali-fixups.timer"   /etc/systemd/system/ali-fixups.timer 0644
link "$R" /etc/systemd/system/timers.target.wants/ali-fixups.timer /etc/systemd/system/ali-fixups.timer
link "$R" /etc/systemd/system/bluebinder.service /dev/null

for i in "$I" "$R"; do e2fsck -fn "$i" >/dev/null && echo "$i: filesystem clean"; done
