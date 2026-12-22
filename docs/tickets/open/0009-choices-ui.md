---
id: 0009
type: feature
area: ui
prio: 75
parent: 0001
blocked-by:
owner: nodisx
created: 2026-12-22
summary: User-facing tooling for every install choice: one choices model, a text menu front end first, a graphical one later
---

# 0009 The choices: user-facing tooling

Today nodisx asks a few questions one after another (ask(): disk, userland,
kernel), plus the one question. The choices are now many and depend on one
another, so they need proper tooling.

## One model, several front ends

- **The answers file is the model.** Every choice is one variable with a
  default, its options, what each option costs (build time, disk, network)
  and what it brings in (licences, binaries such as firmware). Every front
  end only edits that file; `nodisx --plan` and the install read it. An
  automatic install is that file with the defaults.
- **Front end 1: text menus** (POSIX sh and busybox only, so serial, VGA
  text and the licence-failsafe boot all work): one screen per group, a
  summary screen to jump back to any choice, then the plan, then the yes.
- **Front end 2, later: graphical**, on the framebuffer with LVGL (pxx
  builds it; it runs on Rainyday's /dev/fb0 already).

## The choices (groups, in order)

1. Control level: automatic / guided / full control.
2. Disk: which, and how (whole disk; later: alongside).
3. Kernel(s): Rainyday, Linux, the BSDs (only the pairs that fit).
4. Rainyday: experimental PE/NOT support (Windows programs), yes or no
   (sets the kernel build and the userland; automatic: yes).
5. Userland: the from-source userland, Alpine, a BSD's own.
6. Terminal/server or desktop; desktop: X plus a window manager or desktop
   (XFCE, JWM, panorama-x11, ...); graphics drivers for the card found.
7. Network on the installed system: wired, WiFi (SSID, key).
   Users: a root password or a user with its password (0010).
8. Sources: from the disc, a stick, or the network (what was found).
9. Full control only: per part, the source (origin, sha256, licence) to
   browse, a recipe or patch to edit, a repository to pin or swap.

## The odd choices off the default path (full control)

Off the default path the choices get unusual, and the model has to carry
them like any other:

- **The compiler, per part or for all:** pxx (the default where its recipe
  works), gcc (built on site by pxx), clang/LLVM (built on site by gcc, or
  by pxx once its C++ is enough), later others. Each part says which
  compilers can build it: the Linux kernel takes gcc or clang, not pxx;
  C++ parts (harfbuzz, LLVM) not pxx yet; the from-source userland's recipes are pxx's and
  also build with gcc.
- **Picking a compiler adds its build:** clang means building LLVM first
  (hours), and the plan shows that.
- Further along the same line: the C library (pxx's crtl, musl, glibc),
  build flags (optimisation, debug info), the init system, which recipe
  version of a part.

So each option names what it needs (another part, a compiler) and what
it excludes, and the menus offer only what fits, as the kernel x userland
table does today. A choice that breaks a dependency says why and what to
change. The default path never shows these: automatic takes the defaults,
guided shows only the groups above.

The plan screen sums it up: every part, its licence, its source, the
estimated build time, the disk space, and the binaries that are installed
but not built (firmware). Then the one question.

## Done when

A guided install can be made from the text menus alone, every choice can
be changed from the summary, and the answers file it writes reproduces the
same install unattended.
