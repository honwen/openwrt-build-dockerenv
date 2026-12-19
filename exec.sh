#!/bin/bash

set -eu

WORKDIR=$(git rev-parse --show-toplevel)
docker_home="/home/$(sed -n 's+^ARG *USER=++p' "$WORKDIR/Dockerfile.builder")"

touch "$WORKDIR/workdir/.zshrc"
rm -f "$WORKDIR"/workdir/.zcompdump* || :

tty_args=()
if [ -t 0 ]; then
  tty_args=(-t)
fi
docker run --rm -i "${tty_args[@]}" -v "$WORKDIR:/data:ro" -v "$WORKDIR/workdir:$docker_home" \
  -w "$docker_home/immortalwrt/latest" openwrt_builder:trixie "$@"
