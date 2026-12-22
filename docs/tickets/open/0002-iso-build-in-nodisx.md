---
id: 0002
type: feature
area: iso
prio: 80
parent: 0001
blocked-by: 
owner: nodisx
created: 2026-12-22
summary: The ISO build lives in nodisx: iso/build.sh
---

# 0002 The ISO build lives in nodisx: iso/build.sh

`iso/build.sh --sources=all|fetch [--linux-fallback] [--out=FILE]`.
Stages: pxx (from its pinned source), rainyday (kernel and usbhid by
pxx), live (busybox by pxx, nodisx, pxx itself), sources, iso. The build
host needs a C compiler to bootstrap pxx, curl, xorriso; gcc only for the
Linux fallback kernel. Output: out/nodisx-<edition>-x86_64.iso, volume
label NODISX.
