---
id: 0001
type: feature
area: iso
prio: 80
parent: 
blocked-by: 
owner: nodisx
created: 2026-12-22
summary: The release ISO: three projects as binaries, everything else built on the target after the yes
---

# 0001 The release ISO: three projects as binaries, everything else built on the target after the yes

Umbrella for the Frankenstein principle (docs/DESIGN.md). Done when the
full chain runs from the disc on a PC: boot, plan, yes, pxx builds gcc,
gcc and pxx build the chosen kernel, drivers and userland, install, reboot
into it. Children: 0002-0005, 0007, 0009, 0010. Depends on Rainyday 0171-0174 and on gcc by
pxx (the 4.7.4 bridge first); those are planned as done by the time the
chain compiles.
