#!/bin/bash

set -eu
set -x

WORKDIR=$(git rev-parse --show-toplevel)
docker_home="/home/$(sed -n 's+^ARG *USER=++p' $WORKDIR/Dockerfile.builder)"

docker build --pull --progress=plain -t openwrt_builder:bookworm -f ${WORKDIR}/Dockerfile.builder .

imwrt_root=${WORKDIR}/workdir/immortalwrt

imwrt_24_ver='24.10.7'
imwrt_24=$imwrt_root/$imwrt_24_ver

mkdir -p $imwrt_root

if [ ! -d "$imwrt_24/.git" ]; then
  git clone --branch "v$imwrt_24_ver" --depth=1 https://github.com/immortalwrt/immortalwrt.git "$imwrt_24"
fi

if [ "$(git -C "$imwrt_24" rev-parse HEAD)" != "$(git -C "$imwrt_24" rev-list -n 1 "refs/tags/v$imwrt_24_ver")" ]; then
  echo "ERROR: $imwrt_24 is not checked out at v$imwrt_24_ver" >&2
  exit 1
fi

docker run --rm -i -t -v $(pwd)/workdir:$docker_home --workdir="$docker_home/immortalwrt/$imwrt_24_ver" openwrt_builder:bookworm ./scripts/feeds update -a
docker run --rm -i -t -v $(pwd)/workdir:$docker_home --workdir="$docker_home/immortalwrt/$imwrt_24_ver" openwrt_builder:bookworm ./scripts/feeds install -a

rm -rf "$imwrt_24/files"
rm -f "$imwrt_24"/package/feeds/luci/luci-app-{homeproxy,passwall,v2raya,gost,frpc,frps}
rm -f "$imwrt_24"/package/feeds/packages/{sing-box,xray-core,xray-plugin,v2raya,gost,frp,hev-socks5-tunnel}

[ -e $imwrt_24/package/feeds/openwrt-dnsmasq-extra ] ||
  git -C $imwrt_24/package/feeds clone https://github.com/honwen/openwrt-dnsmasq-extra.git --depth=1

[ -e $imwrt_24/package/feeds/openwrt-precompiled-feeds ] ||
  git -C $imwrt_24/package/feeds clone https://github.com/honwen/openwrt-precompiled-feeds.git --depth=1

# homeproxy: pinned, keep in sync with update.sh
hp_ver='v27.919.1.14-r12'
hp_dir=$imwrt_24/package/feeds/luci-app-homeproxy

[ "$(git -C $hp_dir describe --tags --exact-match 2>/dev/null || :)" = "$hp_ver" ] ||
  rm -rf $hp_dir

# [ -e $imwrt_24/package/feeds/homeproxy ] ||
#   git -C $imwrt_24/package/feeds clone https://github.com/immortalwrt/homeproxy.git --branch=dev --depth=1
[ -e $hp_dir ] ||
  git -C $imwrt_24/package/feeds clone https://github.com/szwjp/luci-app-homeproxy.git --branch=$hp_ver --depth=99

[ -e $imwrt_24/package/feeds/luci-app-xray ] ||
  git clone --depth=1 https://github.com/honwen/luci-app-xray-fw4.git "$imwrt_24/package/feeds/luci-app-xray"

cp -Rf ${WORKDIR}/extra/files $imwrt_24/
cp -f ${WORKDIR}/extra/immortalwrt/.config $imwrt_24/

docker run --rm -i -t -v $(pwd)/workdir:$docker_home --workdir="$docker_home/immortalwrt/$imwrt_24_ver" openwrt_builder:bookworm make prepare -j32 V=s

ln -sfn "$imwrt_24_ver" "$imwrt_root/latest"
