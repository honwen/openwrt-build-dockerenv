### Thanks

- https://github.com/immortalwrt/immortalwrt/releases/tag/v24.10.7

### Usage

```bash

# setup
./setup.sh

# exec; workspace in ~/immortalwrt/latest (symlink to the working version)
./exec.sh zsh

cd ~/immortalwrt/latest
make menuconfig
make -j32 V=s
```

### 构建与刷机

日常构建/刷机统一用 `custom/action.sh`（每个环境的配置在 `custom/cutsom/<name>/zzzz_custom`）：

```bash
./custom/action.sh list
./custom/action.sh build <config>
./custom/action.sh flash -y 172.20.0.50 root@172.16.0.10:9508
./custom/action.sh build-and-flash -y <config> 172.20.0.50
```

- **配置类改动**（只改 `zzzz_custom`）优先用 ImageBuilder 组装，约 1 分钟。
  IB 由 `make target/imagebuilder/compile` 生成，内嵌 toolchain/kernel/全部 ipk
  （`CONFIG_IB_STANDALONE`），缓存在 `bin/targets/x86/64/immortalwrt-imagebuilder-*.tar.zst`。
- **包/feed/内核/`.config` 变化**时先源码构建（约 4 分钟），完成后自动重建 IB
  （约 1 分钟）。缓存与状态在 `workdir/.action-state`、`.ib-state`、`.ib-packages`；
  `--force` 只跳过镜像缓存，IB 有效时仍走快路径。
- **镜像裁剪**：`extra/immortalwrt/.config` 关闭了 `TARGET_ROOTFS_EXT4FS`、
  `TARGET_ROOTFS_TARGZ`、`GRUB_EFI_IMAGES`，只生成 `squashfs-combined.img.gz`。
- 刷机用 `sysupgrade -n`（不保留配置；节点/balancer 由镜像里的 `zzzz_custom`
  首次启动重建）。设备按命令行顺序刷，**本机网关必须放最后**。
