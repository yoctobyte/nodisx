# Nodisx design

What Nodisx is for, how it works today, and what is planned. Planned parts
are marked as such; the tickets in `docs/tickets/` hold the work.

## What it does

Boot the disc, choose what to install, read what it will build and under
which licences, say yes. Nodisx compiles the chosen system on the machine,
installs it with a boot loader, and reboots into it.

## The principle: build everything from source, on the user's machine

**Nodisx compiles anything from source, on the user's machine, and then
reuses what it built.**

- **Few binaries ship.** The disc carries pxx (the compiler), Rainyday (the
  kernel, its MIT core with its USB driver usbhid), BusyBox (shell and
  tools) and Limine (the boot loader), each with its complete source on the
  disc. Optionally a Linux kernel as a fallback live system, with its
  source. Everything else reaches the user as source and is built on the
  target: pxx builds gcc, gcc and pxx build the kernels, drivers, userland
  and desktop.
- **The user builds, the user combines.** Parts are combined only in the
  user's own build. The graphics drivers (Linux's GPL-2.0 DRM code, run by
  Rainyday as separate processes) are built on site only. That is a choice,
  not a licence demand (MIT and GPL-2.0 are compatible, and shipping them
  built with their source would be allowed): it keeps every shipped binary
  small and of one licence family. Licences that limit *use* (some
  firmware may only be redistributed unmodified) still bind the user.
- **Everything stays editable.** Every source and recipe is kept on the
  installed disk; any part can be changed and rebuilt, and the installed
  system can rebuild itself.
- **No host.** The disc boots on bare metal; its own live system does all
  the work. Nothing is fetched or compiled before the user's yes.
- **Firmware** (AMD, NVIDIA graphics) is binary nobody can build. It is
  never built, only installed: read from the disc or fetched after the yes,
  and listed in the plan with its licence.

## Editions

`iso/build.sh --sources=fetch|all` builds one of two discs from the same
code path:

| Edition | Disc | Carries | Needs at install |
|---|---|---|---|
| minimal (`--sources=fetch`) | CD (about 130 MB) | the shipped binaries, their sources, the recipes | a working network: the drivers on the disc must drive this machine's card, and the upstreams must be reachable |
| full (`--sources=all`), the normal one | DVD | every pinned source too | nothing: offline |
| everything (some day) | Blu-ray | every kernel, every desktop, histories | nothing |

The installer looks for sources on the disc first (volume label `NODISX`,
under `/sources`), then on a USB stick with the same label, then on the
network, and checks the sha256 each time. The network is the minimal
edition's weak point (unusual network cards, WiFi); the full edition exists
so those machines install anyway.

## The boot menu (Limine, BIOS and UEFI)

- **Install**: Rainyday, the live system and the installer.
- **Licence-failsafe**: only the shipped binaries (Rainyday, usbhid,
  BusyBox, Limine): no firmware, no graphics driver, nothing fetched or
  built. The firmware's framebuffer, USB, and the network cards Rainyday
  has built in (virtio, Intel e1000/e1000e). For looking around, reading
  the sources and licences, starting the install, or when a built driver
  fails.
- **Linux fallback** (planned, ticket 0004): the same live system on a
  Linux kernel, for hardware Rainyday cannot drive.

## The choices

The answers file is the single model of an install: each choice is one
variable with a default, its options, what each costs and what it brings
in. Front ends only edit it: text menus first, a graphical one (LVGL)
later (ticket 0009). Three levels:

1. **Automatic**: the defaults, unattended (an answer file, or
   `nodisx.answers=` on the kernel command line).
2. **Guided**: the main groups below.
3. **Full control**: every source (origin, sha256, licence) to review,
   recipes and patches to edit, repositories to pin or swap, and the odd
   choices (the compiler per part: pxx, gcc, clang; the C library; build
   flags). Each option names what it needs and what it excludes; the menus
   offer only what fits.

The main groups: disk; kernel(s); userland; terminal/server or desktop (a
desktop is X plus a window manager or desktop of the user's choice:
Rainyday runs X fully); network (wired, WiFi); users (ticket 0010); where
the sources come from.

**Rainyday: experimental PE/NOT support (Windows programs), yes or no.**
It sets the kernel build (the NT personality, `CONFIG_RULSW=y`) and the
userland (NOT: the PE loader, ReactOS's userland built whole from source, about
1 h at 8 threads, and later Wine's Direct3D
half). Automatic installs default to yes. Like everything else it is built
on site; the PE side needs clang (ReactOS) and a mingw-w64 gcc (Wine), so
yes adds building those, hours, and the plan says so.

### Kernels and userlands

| | from source (pxx) | Linux userland (Alpine: musl) | BSD userland |
|---|---|---|---|
| Rainyday | yes (the reference pair) | yes (Rainyday runs Linux binaries) | no |
| Linux | yes | yes | no |
| FreeBSD | via its Linux layer, later | via its Linux layer, later | FreeBSD's own, planned |
| NetBSD, OpenBSD, DragonFly | no | no | each its own, planned |

## The one question: the user's informed yes

Before anything is written, the installer shows the plan: every part with
its licence, its pinned source (URL + sha256) and where that source is,
the kernels, the boot loader. Then it asks once:

```
 [Y] I understand; I can read all the source. Proceed.
 [b] Browse first: the plan, and a part's licence texts from its tarball
 [c] Choose: leave parts out
 [l] Later: keep my choices, ask again
 [n] No: stop, nothing written to disk
```

An unattended install has said yes up front; the record says "automated".
The installed system keeps the answer and the plan in `/var/lib/nodisx/`.
`nodisx --plan` shows the plan and writes nothing.

## Recipes

Software is a pinned source (URL + sha256) plus a recipe that builds it on
the target with only what is already there: pxx, a POSIX shell, BusyBox or
toybox, and whatever earlier recipes built (GNU make, the disk tools). No
autoconf or python on the target: what a build would generate with a host
compiler is generated once on a build host and travels with the recipe,
marked as such. The recipes so far live in pxx (`tools/nodisx/`).

## The BSDs as installed systems (proposal; not decided)

Limine cannot load the BSD kernels (no multiboot header), and their root
file systems (FFS, UFS2, ZFS) cannot be made with Linux's tools. Two ways:

- **A.** From the same live system: NetBSD's `makefs` (built by pxx) makes
  the root from the BSD's base sets, the BSD's own EFI loader goes on the
  EFI partition, and Limine chainloads it. NetBSD first, then FreeBSD.
- **B.** Each BSD's own live system, with its own disk tools.

Building them from source on site: NetBSD (`build.sh`, its own gcc) and
FreeBSD (`tools/build/make.py`, gcc as an external toolchain) build from a
Linux-like host; OpenBSD and DragonFly only build on themselves, so they
need a two-stage install.

## Today

- The installer script works: unattended and interactive, the plan and
  the one question, GPT with an EFI partition and ext4, Limine for UEFI and
  BIOS. Tested in QEMU: Alpine, and the from-source userland (14 parts
  compiled on site by pxx), each with Rainyday and Linux.
- The image those tests used has an Alpine live system and is built
  elsewhere. `iso/build.sh` builds the new disc: it boots on Rainyday in
  QEMU (BIOS and UEFI) with its network up; the installer on it is the
  next step (tickets 0002-0005).
- Not yet: gcc built on site by pxx (in progress in pxx), Linux compiled on
  site (needs gcc), the graphics drivers in an install, the BSDs, a real
  WiFi network, an install on real hardware.
