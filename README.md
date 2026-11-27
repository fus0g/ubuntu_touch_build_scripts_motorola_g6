# Ubuntu Touch on the Motorola Moto G6 (ali)

Experimental Ubuntu Touch 24.04-2.x port using Halium 11 on the 4.9 kernel.
Not an official UBports port.

## Sources
| Path in the Halium tree | Source |
|---|---|
| manifest | https://github.com/Halium/android `halium-11.0` |
| kernel/motorola/sdm450 | https://github.com/fus0g/android_kernel_motorola_sdm450 `halium-11.0` |
| device/motorola/ali | https://github.com/fus0g/android_device_motorola_ali `halium-11.0` |
| vendor/motorola/ali, vendor/motorola/msm8953-common | Kizashi-Devices, `relay` |
| system/qcom | LineageOS `lineage-18.1` |
| art, frameworks/native, system/core | Halium + `patches/` here |

## Status
Working: boot, display and GPU, touch, brightness, flashlight, Wi-Fi.

Not working / known problems:
- Camera app crashes (`std::bad_function_call`); the HAL logs `FLASH_EN` GPIO 25 request failures.
- Bluetooth: `bluebinder` is masked, it crash-looped. The kernel now has `BT_HCIVHCI`; not retested.
- UI runs at about 30 fps. See "Frame rate" below.
- Audio, modem, sensors, fingerprint: untested.

## Build
Build host: Ubuntu 22.04 environment.

    scripts/sync.sh  ~/halium11
    scripts/build.sh ~/halium11                     # system.img, vendor.img
    scripts/build.sh ~/halium11 bootimage           # builds the kernel
    scripts/make-bootimg.sh ~/halium11 out/halium-boot-ali.img
    ~/halium11/out/host/linux-x86/bin/simg2img ~/halium11/out/target/product/ali/system.img system.raw.img
    ~/halium11/out/host/linux-x86/bin/simg2img ~/halium11/out/target/product/ali/vendor.img out/vendor.raw.img

Rootfs: `ubuntu-touch-android9plus-rootfs-arm64.tar.gz` from
`https://ci.ubports.com/job/ubuntu-touch-rootfs/job/ubports%252F24.04-2.x/`.
Turn it into `rootfs.img` as described at the top of `scripts/prepare-images.sh`, then:

    scripts/prepare-images.sh system.raw.img rootfs.img out/

## Install
Erases the phone. Unlocked bootloader and TWRP required.

1. TWRP: Wipe > Advanced Wipe > Data > Repair or Change File System > **EXT4**
2. `scripts/install.sh out/` (writes boot and vendor, copies the two images to /data)
3. Reboot to system. Wi-Fi appears about two minutes after boot.

To return to Android: change /data back to F2FS in TWRP and flash the ROM zip.

## Notes for porting
- The Motorola bootloader forces `console=null`; the kernel ignores it, or `run-init` fails.
- Do not add a partial pidfd implementation: glib and Qt break. `pidfd_open` returns ENOSYS.
- The system image is system-as-root, so it must be named `android-rootfs.img` on /data.
- SurfaceFlinger and zygote must be disabled, or the compositor cannot get the HWC client.
- Android's `netd` replaces the host routing rules; `ali-fixups.sh` stops it and restores them.
- Loading the Pronto Wi-Fi driver early in boot resets the phone, so a timer loads it at +120 s.
  Never write to `/dev/wcnss_wlan` before loading it.
- `/run` is mounted noexec.

## Frame rate
Measured while scrolling: median 33 ms between display commits, GPU about 93 % busy, no
underruns, vsync arriving at 60 Hz. Per frame the shell used about 10-12 ms of GPU time and the
system compositor about 20-23 ms. Forcing the GPU to 600 MHz only raised 25 fps to 27 fps.

In `mir2-android-platform` (`real_hwc2_wrapper.cpp`) the HWC 2.0 path creates one layer with
`HWC2_COMPOSITION_CLIENT`, so every frame is composed again by the GPU instead of being scanned
out by the display hardware. Handing the full-screen layer to the HWC (`DEVICE` composition) is
the likely fix; not attempted. `--enable-num-framebuffers-quirk=false` left the UI stuck.
