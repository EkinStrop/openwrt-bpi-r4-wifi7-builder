# OpenWrt 25.12 BPI-R4 WiFi 7 Builder

Automated build system for the **Banana Pi BPI-R4** (BE-14000) router running **OpenWrt 25.12** with **MediaTek MT7996 WiFi 7** and an unrestricted wireless regulatory database.

This project is based on [Rahzadan's OpenWrt 24.10 builder](https://github.com/Rahzadan/openwrt_bpi-r4_mtk_builder), updated for OpenWrt 25.12 with MediaTek's latest WiFi 7 SDK (MP4.3).

## Why this exists

Stock OpenWrt images for the BPI-R4 ship with a regulatory database that blocks or restricts many channels - especially on the **6GHz band** - depending on your configured country code. The `NO-IR` (No Initiate Radiation) flags prevent hostapd from starting an AP on 6GHz in most regions, and DFS restrictions limit 5GHz usage. TX power is also capped per country.

This builder replaces the regulatory database with an unrestricted version, giving you full control over all bands and TX power. It also includes MediaTek's proprietary WiFi 7 SDK patches that are not yet upstream in OpenWrt, providing better MLO, EDCCA, and overall wireless performance.

## What's included

**Wireless:**
- OpenWrt 25.12 (Linux kernel 6.12.74)
- MediaTek WiFi 7 SDK (MP4.3 formal release, March 2026) with MT7996 driver
- 802.11be (WiFi 7) with MLO (Multi-Link Operation), preamble puncturing, enhanced EDCCA
- Unrestricted wireless-regdb - full 2.4/5/6GHz on all country codes, no DFS/NO-IR flags
- Adjustable TX power up to 36 dBm (2.4GHz) and 30 dBm (5GHz/6GHz)

**Software:**
- LuCI web interface (light, bootstrap theme) with firewall and package manager
- LuCI temperature and CPU status monitoring apps
- StrongSwan IPSec VPN with swanctl and OpenSSL
- USB3 storage support (xHCI, UAS)
- Diagnostic tools: iperf3, tcpdump, mt76-test

## Build instructions

### Prerequisites

A Linux machine (or WSL2) running **Ubuntu 24.04** or later. Install build dependencies:

```bash
sudo apt update
sudo apt install build-essential clang flex bison g++ gawk gcc-multilib \
  g++-multilib gettext git libncurses5-dev libssl-dev python3-setuptools \
  rsync swig unzip zlib1g-dev file wget xsltproc libelf-dev python3-dev
```

### Build

```bash
git clone https://github.com/EkinStrop/openwrt-bpi-r4-wifi7-builder.git
cd openwrt-bpi-r4-wifi7-builder
chmod +x build1.sh build2.sh

# Phase 1: Clone repos, apply patches, run MTK autobuild, generate SD card images
./build1.sh

# Phase 2: Add extra packages (LuCI, StrongSwan, USB, tools) and rebuild
./build2.sh
```

The full build takes roughly **1-2 hours** depending on CPU cores and internet speed. Most of the time is spent cloning the MediaTek feeds repo (slow server) and compiling the GCC cross-toolchain.

### What the build scripts do

**build1.sh** (Phase 1):
1. Clones OpenWrt 25.12 and MediaTek mtk-openwrt-feeds (pinned to known-good commits)
2. Removes all stock and MTK wireless regulatory database patches
3. Applies the unrestricted regdb patch (500-tx_power.patch) and custom Makefile
4. Removes the problematic strongswan UCI patch from MTK feeds
5. Disables the perf package to save build time
6. Runs MediaTek autobuild.sh with target filogic-mac80211-mt798x_rfb-wifi7_nic
7. Patches filogic.mk to restore SD card image generation (MTK autobuild strips it)
8. Rebuilds to generate sdcard.img.gz alongside the sysupgrade images

**build2.sh** (Phase 2):
1. Clones extra LuCI apps (temperature and CPU monitoring) into the feeds
2. Updates and installs all OpenWrt feeds
3. Appends extra package selections to .config (LuCI, StrongSwan, USB, tools)
4. Runs make defconfig to resolve dependencies
5. Rebuilds the firmware with all extra packages included

### WSL2 (Windows Subsystem for Linux)

If building on Windows via WSL2, the Windows PATH gets inherited into the Linux environment. Paths containing parentheses (like "Program Files (x86)") break the build. To fix this, add the following to /etc/wsl.conf and restart WSL (wsl --shutdown):

```ini
[interop]
appendWindowsPath = false
```

The build scripts also sanitize PATH automatically as a fallback.

**Important:** Build in the WSL native filesystem (~/), not on /mnt/c/. Building on the Windows filesystem is extremely slow due to the translation layer.

## Output images

After the build completes, firmware images are in openwrt/bin/targets/mediatek/filogic/:

| Image | Description |
|-------|-------------|
| *-bpi-r4-sdcard.img.gz | **SD card image.** Flash to a microSD with Balena Etcher, insert into the BPI-R4, and boot. Contains bootloader, recovery, and root filesystem. |
| *-bpi-r4-squashfs-sysupgrade.itb | **Sysupgrade image.** Upload via LuCI (System > Flash Firmware) from an existing OpenWrt installation. |
| *-bpi-r4-initramfs-recovery.itb | **Recovery image.** Boots once into RAM for rescue operations without writing to storage. |

### Flashing to SD card

Use [Balena Etcher](https://etcher.balena.io/) (handles .gz files directly) or the command line:

```bash
gunzip -c openwrt-mediatek-filogic-bananapi_bpi-r4-sdcard.img.gz | sudo dd of=/dev/sdX bs=4M status=progress
sync
```

Replace /dev/sdX with your actual SD card device.

### Sysupgrade from existing OpenWrt

Upload *-squashfs-sysupgrade.itb via the LuCI web interface at System > Flash Firmware.

> **Important:** Do NOT keep settings when upgrading from OpenWrt 24.10 to 25.12. Network interface names and configuration formats have changed between versions. Start with a clean config.

## Repository structure

```
.
|-- build1.sh                        Phase 1: clone, patch, autobuild, sdcard image
|-- build2.sh                        Phase 2: extra packages and final build
|-- files/
|   |-- 500-tx_power.patch           Unrestricted wireless-regdb (replaces db.txt)
|   |-- regdb.Makefile               Custom Makefile to compile regdb from patched source
|   |-- patch-filogic.py             Restores sdcard.img.gz artifacts in filogic.mk
|   |-- restore-sdcard-artifacts.sh  Shell wrapper for sdcard artifact restoration
|   |-- rahz_build.config            Reference config from the original 24.10 builder
|-- .gitignore
|-- README.md
```

## Pinned versions

| Component | Branch / Commit | Notes |
|-----------|----------------|-------|
| OpenWrt | openwrt-25.12 / 34ae6ba2d8 | Stable 25.12 branch |
| mtk-openwrt-feeds | master / 9b5754e3a3 | WiFi 7 MP4.3 formal release (2026-03-13) |
| Kernel | 6.12.74 | MediaTek Filogic (MT7988) target |
| Autobuild target | filogic-mac80211-mt798x_rfb-wifi7_nic | Covers MT7988 + MT7996 WiFi 7 |

To update to a newer OpenWrt or MTK feeds version, change the commit hashes in build1.sh. Be aware that newer commits may introduce breaking changes that require patch adjustments.

## Patches explained

### 500-tx_power.patch

Replaces the entire db.txt file in the wireless-regdb package. Every country code gets the same unrestricted rules:

- **2.4 GHz:** 2400-2483.5 MHz @ 40 MHz, 36 dBm (no restrictions)
- **5 GHz:** 5170-5895 MHz @ 160 MHz, 30 dBm (no DFS, no NO-IR)
- **6 GHz:** 5925-7125 MHz @ 320 MHz, 30 dBm (no NO-IR, no NO-OUTDOOR)
- **60 GHz:** 57000-66000 MHz @ 2160 MHz, 40 dBm

### regdb.Makefile

Replaces the stock OpenWrt wireless-regdb Makefile. The key change is that it compiles regulatory.db directly from the patched db.txt source using db2fw.py, bypassing the cryptographic signature verification that would reject the modified database.

### patch-filogic.py

The MediaTek autobuild script modifies OpenWrt's filogic.mk image definitions and removes the sdcard.img.gz artifact generation for the BPI-R4. This Python script patches it back in after the autobuild completes, with adjusted partition offsets to accommodate the larger MTK SDK initramfs image (38MB vs stock ~20MB).

## Credits

- [Rahzadan](https://github.com/Rahzadan/openwrt_bpi-r4_mtk_builder) - Original OpenWrt 24.10 build system for BPI-R4
- [MediaTek](https://git01.mediatek.com/openwrt/feeds/mtk-openwrt-feeds) - WiFi 7 SDK (mtk-openwrt-feeds)
- [woziwrt](https://github.com/woziwrt/bpi-r4-openwrt-builder) - Thermal zone and other community patches
