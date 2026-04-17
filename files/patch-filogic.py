#!/usr/bin/env python3
"""
Patch filogic.mk to restore sdcard.img.gz artifacts for BPI-R4.
The MTK autobuild strips these - this script adds them back with
adjusted offsets to accommodate the larger MTK SDK initramfs image.
Run from the openwrt directory.
"""
import re
import sys

FILOGIC_MK = "target/linux/mediatek/image/filogic.mk"

try:
    with open(FILOGIC_MK, "r") as f:
        content = f.read()
except FileNotFoundError:
    print(f"ERROR: {FILOGIC_MK} not found. Run from the openwrt directory.")
    sys.exit(1)

# Check if sdcard artifacts already exist in bpi-r4-common
m = re.search(r'define Device/bananapi_bpi-r4-common\n(.*?)endef', content, re.DOTALL)
if m and 'ARTIFACT/sdcard.img.gz' in m.group(1):
    print("sdcard artifacts already present in bpi-r4-common, skipping.")
    sys.exit(0)

# The complete correct bpi-r4-common section
# - Keeps MTK SDK package names and DTS overlays
# - Adds back ARTIFACTS for sdcard, emmc, snand
# - Offsets adjusted: initramfs check-size 44m->56m, subsequent pads shifted +12M
new_section = r"""define Device/bananapi_bpi-r4-common
  DEVICE_VENDOR := Bananapi
  DEVICE_DTS_DIR := $(DTS_DIR)/
  DEVICE_DTS_LOADADDR := 0x45f00000
  DEVICE_DTS_OVERLAY:= \
	mt7988a-bananapi-bpi-r4-emmc \
	mt7988a-bananapi-bpi-r4-rtc \
	mt7988a-bananapi-bpi-r4-sd \
	mt7988a-bananapi-bpi-r4-spim-nand \
	mt7988a-bananapi-bpi-r4-spim-nand-nmbm
  DEVICE_DTC_FLAGS := --pad 4096
  DEVICE_PACKAGES := kmod-hwmon-pwmfan kmod-i2c-mux-pca954x kmod-eeprom-at24 \
		     kmod-rtc-pcf8563 kmod-sfp kmod-usb3 e2fsprogs f2fsck mkf2fs mt7988-wo-firmware
  DEVICE_COMPAT_VERSION := 1.1
  DEVICE_COMPAT_MESSAGE := The non-switch ports were renamed to match the board/case labels
  KERNEL_LOADADDR := 0x46000000
  KERNEL := kernel-bin | gzip
  KERNEL_INITRAMFS := kernel-bin | lzma | \
	fit lzma $$(KDIR)/image-$$(firstword $$(DEVICE_DTS)).dtb with-initrd | pad-to 64k
  IMAGES := sysupgrade.itb
  KERNEL_INITRAMFS_SUFFIX := -recovery.itb
  ARTIFACTS := \
	       emmc-gpt.bin emmc-preloader.bin emmc-bl31-uboot.fip \
	       sdcard.img.gz \
	       snand-preloader.bin snand-bl31-uboot.fip
  ARTIFACT/emmc-gpt.bin		:= mt798x-gpt emmc
  ARTIFACT/emmc-preloader.bin	:= mt7988-bl2 emmc-comb
  ARTIFACT/emmc-bl31-uboot.fip	:= mt7988-bl31-uboot $$(DEVICE_NAME)-emmc
  ARTIFACT/snand-preloader.bin	:= mt7988-bl2 spim-nand-ubi-comb
  ARTIFACT/snand-bl31-uboot.fip	:= mt7988-bl31-uboot $$(DEVICE_NAME)-snand
  ARTIFACT/sdcard.img.gz	:= mt798x-gpt sdmmc |\
				   pad-to 17k | mt7988-bl2 sdmmc-comb |\
				   pad-to 6656k | mt7988-bl31-uboot $$(DEVICE_NAME)-sdmmc |\
				$(if $(CONFIG_TARGET_ROOTFS_INITRAMFS),\
				   pad-to 12M | append-image-stage initramfs-recovery.itb | check-size 56m |\
				) \
				   pad-to 56M | mt7988-bl2 spim-nand-ubi-comb |\
				   pad-to 57M | mt7988-bl31-uboot $$(DEVICE_NAME)-snand |\
				   pad-to 63M | mt7988-bl2 emmc-comb |\
				   pad-to 64M | mt7988-bl31-uboot $$(DEVICE_NAME)-emmc |\
				   pad-to 68M | mt798x-gpt emmc |\
				$(if $(CONFIG_TARGET_ROOTFS_SQUASHFS),\
				   pad-to 76M | append-image squashfs-sysupgrade.itb | check-size |\
				) \
				  gzip
  KERNEL_IN_UBI := 1
  IMAGE/sysupgrade.itb := append-kernel | fit gzip $$(KDIR)/image-$$(firstword $$(DEVICE_DTS)).dtb external-with-rootfs | pad-rootfs | append-metadata
ifeq ($(DUMP),)
  IMAGE_SIZE := $$(shell expr 64 + $$(CONFIG_TARGET_ROOTFS_PARTSIZE))m
endif
endef"""

result = re.sub(
    r'define Device/bananapi_bpi-r4-common\n.*?endef',
    new_section,
    content,
    count=1,
    flags=re.DOTALL
)

if result == content:
    print("ERROR: Could not find bpi-r4-common section to replace")
    sys.exit(1)

with open(FILOGIC_MK, "w") as f:
    f.write(result)

print("Successfully patched bpi-r4-common with sdcard.img.gz artifacts")
print("Offsets adjusted for larger MTK SDK initramfs (check-size 56m, pads shifted +12M)")
