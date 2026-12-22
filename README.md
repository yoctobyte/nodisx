# Nodisx

An installer that builds the whole system from source, on the machine it
installs. The disc carries a few binaries (the pxx compiler, the Rainyday
kernel, BusyBox, the Limine boot loader), each with its source; everything
else is compiled on the target, after you have seen what it will build and
said yes.

Nodisx is a study project, written with AI assistance, and experimental.
Try it in a virtual machine first: it erases the disk you pick.

- Kernels: Rainyday, Linux (both may be installed; the first boots by
  default). The BSDs are planned.
- Userlands:
  - `alpine`: quick, Alpine's packages, bootstrapped by apk from the mirror;
  - `source`: from source, pxx's recipes (toybox, mksh, busybox, make, xz,
    e2fsprogs, util-linux, dhcpcd, dropbear, curl, ...) compiled on the
    machine by pxx.
- Disk: GPT, an EFI partition, optional swap, ext4 root; Limine for UEFI
  and BIOS.
- Network: wired DHCP, or WiFi (wpa_supplicant) when nothing wired is up.

## Use

```sh
nodisx                          # asks: disk, userland, kernels, ..., then the one question
nodisx --answers=FILE           # unattended (the variables are listed at the top of the script)
nodisx --plan [--answers=FILE]  # what it would install, each part's licence and source; writes nothing
# at boot: nodisx.answers=URL (or a path) on the kernel command line
# installs unattended from that file
```

Before anything is written, an install shows what it will build or fetch,
each part with its licence and pinned source, and asks once: **Y**
(proceed), **b** (browse the list and each part's licence texts), **c**
(choose: leave parts out), **l** (later), **n** (no). The installed system
keeps the answer and that list in `/var/lib/nodisx/`.

## Building the disc

```sh
iso/build.sh [--sources=fetch|all] [--out=FILE]
```

`fetch` (the default) makes the minimal disc, about 130 MB: the sources are
fetched during the install. `all` puts every pinned source on the disc, for
installing without a network. The build host needs git, make, curl,
sha256sum, xorriso, python3, and gcc for one step (the BusyBox recipe's
generated headers). pxx is built from its own source, seeded by its pinned
binary.

## Status

- The installer, in QEMU: Alpine and the from-source userland (14 parts
  compiled on site by pxx), each with Rainyday and Linux, by UEFI and BIOS;
  unattended and interactive (`tests/plan-interactive.sh`, no root or QEMU
  needed).
- `iso/build.sh`: both discs build (minimal 127 MB, full 187 MB: today's
  recipes' sources) and boot on Rainyday in QEMU, by BIOS and UEFI, with
  the network up and the USB keyboard driver running; the Licence-failsafe
  entry too. Running the installer from the disc is the next step: it
  still needs disk tools on the disc and a way to read the disc's
  `/sources` (tickets 0003, 0005).
- Not yet: gcc built on site, Linux compiled on site, the BSDs, WiFi on a
  real network, an install on real hardware. See `docs/DESIGN.md` and
  `docs/tickets/`.

## Licence

MIT (`LICENSE`). What Nodisx installs keeps its own licences; the plan
lists each one before anything is built.

Related: [pxx](https://github.com/yoctobyte/pxx) (the compiler) and
[Rainyday](https://github.com/yoctobyte/rainyday) (the kernel).
