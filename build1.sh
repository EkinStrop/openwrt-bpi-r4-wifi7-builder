#!/bin/bash

### OpenWrt 25.12 Build Script for BPI-R4 (BE-14000) with WiFi 7
### Based on Rahzadan's builder, updated for OpenWrt 25.12 + MTK feeds

### Sanitize PATH - remove Windows paths that break builds in WSL (parentheses in "Program Files (x86)")
export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '/mnt/' | tr '\n' ':' | sed 's/:$//')

### delete old folders (if they exist) for a clean build
rm -rf openwrt
rm -rf mtk-openwrt-feeds

### clone required repos
### OpenWrt 25.12 pinned to a known-good commit
git clone --branch openwrt-25.12 https://git.openwrt.org/openwrt/openwrt.git openwrt
cd openwrt; git checkout 34ae6ba2d861e710e3c130c95cdb7eb4a1286121; cd -;

### MediaTek mtk-openwrt-feeds (WiFi 7 SDK, master branch) pinned to a known-good commit
git clone --branch master https://git01.mediatek.com/openwrt/feeds/mtk-openwrt-feeds
cd mtk-openwrt-feeds; git checkout 9b5754e3a361635595ea31a14176b14169e69d18; cd -;

###
### Apply patches
###

### wireless-regdb: remove ALL country-specific wireless restrictions
### This enables full 2.4/5/6GHz access with adjustable TX power on all country codes
rm -f openwrt/package/firmware/wireless-regdb/patches/*
rm -f mtk-openwrt-feeds/autobuild/unified/filogic/mac80211/25.12/files/package/firmware/wireless-regdb/patches/*
cp files/500-tx_power.patch mtk-openwrt-feeds/autobuild/unified/filogic/mac80211/25.12/files/package/firmware/wireless-regdb/patches/
cp files/regdb.Makefile openwrt/package/firmware/wireless-regdb/Makefile

### Remove MTK's strongswan UCI support patch (causes build issues)
rm -f mtk-openwrt-feeds/25.12/patches-feeds/108-strongswan-add-uci-support.patch 2>/dev/null || true

### EEPROM TX power fix for BE14 boards with zeros in EEPROM
### Some BPI-R4-NIC-BE14 WiFi modules ship with zeros instead of valid tx_power values
### This patch uses firmware defaults for any zero entries while keeping the rest of EEPROM intact
wget -q https://github.com/openwrt/mt76/commit/aaf90b24fde77a38ee9f0a60d7097ded6a94ad1f.patch \
  -O openwrt/package/kernel/mt76/patches/9997-use-tx_power-from-default-fw-if-EEPROM-contains-0s.patch

### Disable perf package to save build time
sed -i 's/CONFIG_PACKAGE_perf=y/# CONFIG_PACKAGE_perf is not set/' \
    mtk-openwrt-feeds/autobuild/unified/filogic/mac80211/25.12/defconfig 2>/dev/null || true

###
### Phase 1: Run MTK autobuild (compiles toolchain, kernel, packages, and base images)
###
cd openwrt
bash ../mtk-openwrt-feeds/autobuild/unified/autobuild.sh filogic-mac80211-mt798x_rfb-wifi7_nic log_file=make

###
### Phase 1b: Restore SD card image generation
### The MTK autobuild strips sdcard.img.gz artifact definitions from filogic.mk.
### This script patches them back with adjusted partition offsets for the larger MTK SDK images.
###
python3 ../files/patch-filogic.py

### Rebuild to generate sdcard.img.gz (-i ignores errors from unrelated device targets)
make -j$(nproc) -i V=s

exit 0
