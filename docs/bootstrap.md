# The bootstrap set

What the Nodisx ISO carries: the tooling to fetch and build, as binaries,
each with its source on the same disk (user, 2026-11-27). Everything else
is pulled from the network during the install (pinned URL + sha256) and
compiled there.

| Need | Binary | Licence |
|---|---|---|
| kernel | Rainyday Kernel (built by pxx) | MIT |
| compiler | pxx | compiler MPL-2.0, runtime zlib |
| boot loader | Limine | BSD-2 |
| shell | mksh (or dash) | MirBSD (or BSD-3) |
| base tools: coreutils, tar, gzip, sha256sum, patch, mount, vi | toybox | 0BSD |
| HTTPS downloads | curl with mbedTLS (BearSSL as fallback) | curl (MIT-style), Apache-2.0 |
| CA certificates | Mozilla CA bundle | MPL-2.0 |
| xz, zstd, bzip2 archives | xz-utils, zstd, bzip2 | 0BSD, BSD-3, bzip2 (BSD-style) |
| DHCP | dhcpcd | BSD-2 |
| remote login | dropbear | MIT |
| git | git | GPL-2.0 |
| C/C++ toolchain where pxx isn't enough (GPU drivers, binutils...) | gcc + binutils (with gmp, mpfr, mpc) | GPL-3.0, LGPL |

Not on the list on purpose:

- **git (GPL-2):** sources are pinned as tarballs (URL + sha256); git hosts
  serve any commit as a tarball. git itself can be compiled on site.
- **busybox, GNU make, sfdisk, mke2fs, mkfs.fat (GPL):** compiled on site
  from the source on the ISO, before they are used.

TLS choice (2026-11-24): mbedTLS over BearSSL: maintained, TLS 1.3 (BearSSL
stops at TLS 1.2, last release 2018). Both permissive.

The list grows only when the installer needs something before it can
compile it (candidates: a pager, nvi or mg, an `ip` if toybox's stays
unfinished).

To do (2026-11-26): a permissive make for the bootstrap set, in case
something needs a make before GNU make is compiled. Nodisx's own recipes
don't need one: on site, pxx compiles the recorded unit lists with only a
shell and toybox. Candidates (not yet checked):
- **bmake** (NetBSD make, BSD; FreeBSD's make);
- **pdpmake** (Ron Yorston, public domain, POSIX make);
- OpenBSD make (BSD, less portable).

None of them reads GNU make's dialect, so GNU make stays, compiled on site
(done at pxx, tools/nodisx/make).
