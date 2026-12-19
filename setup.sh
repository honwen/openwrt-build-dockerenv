#!/bin/bash

set -eu
set -x

WORKDIR=$(git rev-parse --show-toplevel)
docker_home="/home/$(sed -n 's+^ARG *USER=++p' "$WORKDIR/Dockerfile.builder")"
builder_image='openwrt_builder:trixie'

docker build --pull --progress=plain -t "$builder_image" -f "$WORKDIR/Dockerfile.builder" "$WORKDIR"

imwrt_root=${WORKDIR}/workdir/immortalwrt

imwrt_ver='25.12.2'
imwrt_dir=$imwrt_root/$imwrt_ver

run_builder() {
  docker run --rm -v "$WORKDIR/workdir:$docker_home" \
    --workdir="$docker_home/immortalwrt/$imwrt_ver" "$builder_image" "$@"
}

mkdir -p "$imwrt_root"

if [ ! -d "$imwrt_dir/.git" ]; then
  git clone --branch "v$imwrt_ver" --depth=1 https://github.com/immortalwrt/immortalwrt.git "$imwrt_dir"
fi

release_rev=$(git -C "$imwrt_dir" rev-parse --verify "refs/tags/v${imwrt_ver}^{commit}")
if [ "$(git -C "$imwrt_dir" rev-parse HEAD)" != "$release_rev" ]; then
  echo "ERROR: $imwrt_dir is not checked out at v$imwrt_ver" >&2
  exit 1
fi

# Refresh cached host tool paths when reusing a tree with a new builder.
if [ -f "$imwrt_dir/staging_dir/host/.prereq-build" ]; then
  unlink "$imwrt_dir/staging_dir/host/.prereq-build"
fi
run_builder sh -ec 'make prepare-mk && ./scripts/feeds update -a && ./scripts/feeds install -a'

rm -rf "$imwrt_dir/files"
rm -f "$imwrt_dir"/package/feeds/luci/luci-app-{homeproxy,passwall,v2raya,gost,frpc,frps}
rm -f "$imwrt_dir"/package/feeds/packages/{sing-box,xray-core,xray-plugin,v2raya,gost,frp,hev-socks5-tunnel}

[ -e "$imwrt_dir/package/feeds/openwrt-dnsmasq-extra" ] ||
  git -C "$imwrt_dir/package/feeds" clone https://github.com/honwen/openwrt-dnsmasq-extra.git --depth=1

[ -e "$imwrt_dir/package/feeds/openwrt-precompiled-feeds" ] ||
  git -C "$imwrt_dir/package/feeds" clone https://github.com/honwen/openwrt-precompiled-feeds.git --depth=1

# homeproxy: pinned, keep in sync with update.sh
hp_ver='v27.919.1.14-r12'
hp_dir=$imwrt_dir/package/feeds/luci-app-homeproxy

[ "$(git -C "$hp_dir" describe --tags --exact-match 2>/dev/null || :)" = "$hp_ver" ] ||
  rm -rf "$hp_dir"

[ -e "$hp_dir" ] ||
  git -C "$imwrt_dir/package/feeds" clone https://github.com/szwjp/luci-app-homeproxy.git --branch="$hp_ver" --depth=99

[ -e "$imwrt_dir/package/feeds/luci-app-xray" ] ||
  git clone --depth=1 https://github.com/honwen/luci-app-xray-fw4.git "$imwrt_dir/package/feeds/luci-app-xray"

cp -Rf "$WORKDIR/extra/files" "$imwrt_dir/"
cp -f "$WORKDIR/extra/immortalwrt/.config" "$imwrt_dir/"

run_builder sh -ec 'make defconfig && make prepare -j"$(nproc)" V=s'

ln -sfn "$imwrt_ver" "$imwrt_root/latest"
