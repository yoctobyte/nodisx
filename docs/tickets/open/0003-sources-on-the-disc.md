---
id: 0003
type: feature
area: iso
prio: 70
parent: 0001
blocked-by: 
owner: nodisx
created: 2026-12-22
summary: --sources=all puts every pinned source under /sources; the installer reads the disc, then a stick, then the network
---

# 0003 --sources=all puts every pinned source under /sources; the installer reads the disc, then a stick, then the network

One sources.lock in nodisx (file, sha256, url, licence), assembled from the
recipes it pins (pxx tools/nodisx, nodisx's own, and the desktop projects' recipes once their repos are public). all:
the tarballs under /sources on the disc. fetch: none. On the target: the
disc (/dev/sr0, label NODISX), a USB stick with the same label, then the
network; the sha256 is checked either way. Until Rainyday 0172/0173: test
with a stick or with the sources in the initramfs.
