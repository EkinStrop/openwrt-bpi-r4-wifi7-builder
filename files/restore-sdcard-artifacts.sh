#!/bin/bash
# Restore sdcard.img.gz and other flash artifacts for BPI-R4
# The MTK autobuild strips these from filogic.mk - this script adds them back
# Must be run from the openwrt directory after autobuild completes

FILOGIC_MK="target/linux/mediatek/image/filogic.mk"

if [ ! -f "$FILOGIC_MK" ]; then
    echo "ERROR: $FILOGIC_MK not found. Run from the openwrt directory."
    exit 1
fi

# Check if sdcard artifacts already exist specifically in bpi-r4-common section
if awk '/define Device\/bananapi_bpi-r4-common/,/^endef/' "$FILOGIC_MK" | grep -q 'ARTIFACT/sdcard.img.gz'; then
    echo "sdcard artifacts already present in bpi-r4-common, skipping."
    exit 0
fi

# Find the bpi-r4-common section and add artifacts after KERNEL_LOADADDR
# We use python for reliable multiline insertion since sed is tricky with Makefile syntax
python3 << 'PYEOF'
import re

with open("target/linux/mediatek/image/filogic.mk", "r") as f:
    content = f.read()

# The artifact block to insert (after KERNEL_LOADADDR line in bpi-r4-common)
artifact_block = """  KERNEL_INITRAMFS_SUFFIX := -recovery.itb
  ARTIFACTS := \\
	       emmc-gpt.bin emmc-preloader.bin emmc-bl31-uboot.fip \\
	       sdcard.img.gz \\
	       snand-preloader.bin snand-bl31-uboot.fip
  ARTIFACT/emmc-gpt.bin\t\t:= mt798x-gpt emmc
  ARTIFACT/emmc-preloader.bin\t:= mt7988-bl2 emmc-comb
  ARTIFACT/emmc-bl31-uboot.fip\t:= mt7988-bl31-uboot $$(DEVICE_NAME)-emmc
  ARTIFACT/snand-preloader.bin\t:= mt7988-bl2 spim-nand-ubi-comb
  ARTIFACT/snand-bl31-uboot.fip\t:= mt7988-bl31-uboot $$(DEVICE_NAME)-snand
  ARTIFACT/sdcard.img.gz\t:= mt798x-gpt sdmmc |\\
\t\t\t\t   pad-to 17k | mt7988-bl2 sdmmc-comb |\\
\t\t\t\t   pad-to 6656k | mt7988-bl31-uboot $$(DEVICE_NAME)-sdmmc |\\
\t\t\t\t$(if $(CONFIG_TARGET_ROOTFS_INITRAMFS),\\
\t\t\t\t   pad-to 12M | append-image-stage initramfs-recovery.itb | check-size 56m |\\
\t\t\t\t) \\
\t\t\t\t   pad-to 56M | mt7988-bl2 spim-nand-ubi-comb |\\
\t\t\t\t   pad-to 57M | mt7988-bl31-uboot $$(DEVICE_NAME)-snand |\\
\t\t\t\t   pad-to 63M | mt7988-bl2 emmc-comb |\\
\t\t\t\t   pad-to 64M | mt7988-bl31-uboot $$(DEVICE_NAME)-emmc |\\
\t\t\t\t   pad-to 68M | mt798x-gpt emmc |\\
\t\t\t\t$(if $(CONFIG_TARGET_ROOTFS_SQUASHFS),\\
\t\t\t\t   pad-to 76M | append-image squashfs-sysupgrade.itb | check-size |\\
\t\t\t\t) \\
\t\t\t\t  gzip"""

# Find the bpi-r4-common section's KERNEL_LOADADDR line and insert after it
# Pattern: in bpi-r4-common block, find "KERNEL_LOADADDR := 0x46000000"
# and add artifacts after it

# Split into lines for precise editing
lines = content.split('\n')
in_r4_common = False
insert_idx = None

for i, line in enumerate(lines):
    if 'define Device/bananapi_bpi-r4-common' in line:
        in_r4_common = True
    if in_r4_common and 'KERNEL_LOADADDR := 0x46000000' in line:
        insert_idx = i + 1
        break

if insert_idx is None:
    print("ERROR: Could not find KERNEL_LOADADDR in bpi-r4-common section")
    exit(1)

# Insert the artifact block
lines.insert(insert_idx, artifact_block)

with open("target/linux/mediatek/image/filogic.mk", "w") as f:
    f.write('\n'.join(lines))

print("Successfully added sdcard.img.gz and other flash artifacts to bpi-r4-common")
PYEOF
