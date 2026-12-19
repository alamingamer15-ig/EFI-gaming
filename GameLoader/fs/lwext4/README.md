# Vendored lwext4 (EXT2-only)

Upstream: https://github.com/gkostka/lwext4

This directory contains the upstream lwext4 library source and headers needed for
EXT2 support, copied from the upstream master branch on 2026-12-19.

Configuration is in `include/ext4_config.h`:
- `CONFIG_EXT_FEATURE_SET_LVL = F_SET_EXT2`
- journaling, xattrs, extents, directory indexing, and debug output disabled
- read-only mount in the GameLoader adapter

The upstream `src/ext4_extent.c` and `src/ext4_xattr.c` files are deliberately
not vendored. They carry GPLv2-only notices; EXT2 mode does not need them.
The copied source and headers retain their individual copyright and BSD-3-Clause
license notices. Do not remove those notices.

The GameLoader adapter is in `../bios_disk.c`. It exposes the existing BIOS
EDD USB disk as a 512-byte-sector lwext4 block device and mounts only the
existing MBR EXT2 partition. The filesystem is mounted read-only.
