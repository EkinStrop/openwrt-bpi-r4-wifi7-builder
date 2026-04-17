#!/bin/bash

### 2nd Build - Add extra packages on top of MTK autobuild ###
### For OpenWrt 25.12 - BPI-R4 ###

set -e

### Sanitize PATH - remove Windows paths that break builds in WSL
export PATH=$(echo "$PATH" | tr ':' '\n' | grep -v '/mnt/' | tr '\n' ':' | sed 's/:$//')

cd openwrt

### extra LuCI apps
git clone https://github.com/gSpotx2f/luci-app-temp-status.git feeds/luci/applications/luci-app-temp-status 2>/dev/null || true
git clone https://github.com/gSpotx2f/luci-app-cpu-status.git feeds/luci/applications/luci-app-cpu-status 2>/dev/null || true

### Update and install all OpenWrt feeds
./scripts/feeds update -a
./scripts/feeds install -a

### Enable extra packages on top of autobuild config
### (Don't replace .config entirely - the autobuild already created a valid 25.12 config)
cat >> .config << 'EXTRA'

### Extra LuCI apps
CONFIG_PACKAGE_luci-app-temp-status=y
CONFIG_PACKAGE_luci-app-cpu-status=y

### LuCI web interface
CONFIG_PACKAGE_luci-light=y
CONFIG_PACKAGE_luci-theme-bootstrap=y
CONFIG_PACKAGE_luci-app-firewall=y
CONFIG_PACKAGE_luci-app-package-manager=y

### USB support
CONFIG_PACKAGE_kmod-usb3=y
CONFIG_PACKAGE_kmod-usb-xhci-mtk=y
CONFIG_PACKAGE_kmod-usb-storage=y
CONFIG_PACKAGE_kmod-usb-storage-extras=y
CONFIG_PACKAGE_kmod-usb-storage-uas=y

### Tools
CONFIG_PACKAGE_iperf3=y
CONFIG_PACKAGE_tcpdump=y
CONFIG_PACKAGE_mt76-test=y

### mjpg-streamer (webcam streaming)
CONFIG_PACKAGE_luci-app-mjpg-streamer=y
CONFIG_PACKAGE_mjpg-streamer=y
CONFIG_PACKAGE_kmod-video-core=y
CONFIG_PACKAGE_kmod-video-uvc=y

### StrongSwan VPN
CONFIG_PACKAGE_strongswan=y
CONFIG_PACKAGE_strongswan-default=y
CONFIG_PACKAGE_strongswan-mod-aes=y
CONFIG_PACKAGE_strongswan-mod-hmac=y
CONFIG_PACKAGE_strongswan-mod-sha1=y
CONFIG_PACKAGE_strongswan-mod-sha2=y
CONFIG_PACKAGE_strongswan-mod-nonce=y
CONFIG_PACKAGE_strongswan-mod-random=y
CONFIG_PACKAGE_strongswan-mod-x509=y
CONFIG_PACKAGE_strongswan-mod-revocation=y
CONFIG_PACKAGE_strongswan-mod-pubkey=y
CONFIG_PACKAGE_strongswan-mod-pkcs1=y
CONFIG_PACKAGE_strongswan-mod-pem=y
CONFIG_PACKAGE_strongswan-mod-openssl=y
CONFIG_PACKAGE_strongswan-mod-kernel-netlink=y
CONFIG_PACKAGE_strongswan-mod-socket-default=y
CONFIG_PACKAGE_strongswan-mod-stroke=y
CONFIG_PACKAGE_strongswan-mod-updown=y
CONFIG_PACKAGE_strongswan-mod-vici=y
CONFIG_PACKAGE_strongswan-swanctl=y
EXTRA

### Resolve config (fills in defaults for new options)
make defconfig

### uncomment the line below to make your own config instead
#make menuconfig

### Build with all cores
make -j$(nproc) V=s

exit 0
