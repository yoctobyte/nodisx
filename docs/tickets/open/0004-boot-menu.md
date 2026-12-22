---
id: 0004
type: feature
area: iso
prio: 70
parent: 0001
blocked-by: 
owner: nodisx
created: 2026-12-22
summary: Limine boots the disc (BIOS and UEFI): Install, Licence-failsafe, Linux fallback
---

# 0004 Limine boots the disc (BIOS and UEFI): Install, Licence-failsafe, Linux fallback

No GRUB. Entries:
- **Install** (Rainyday): the live system and the installer.
- **Licence-failsafe** (Rainyday): the shipped binaries only (Rainyday
  core, usbhid, busybox, Limine): firmware framebuffer, virtio and
  e1000/e1000e, USB; nothing fetched or built. Look around, read sources
  and licences, start the install from there.
- **Linux fallback** (with --linux-fallback): the same live system on a
  Linux kernel built from its pinned source by gcc on the build host,
  shipped with that source.
