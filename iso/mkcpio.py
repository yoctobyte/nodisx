#!/usr/bin/env python3
"""mkcpio.py OUT.cpio ROOTDIR [OWNERS] — a newc cpio (initramfs) of ROOTDIR.

Everything is owned by root, except the paths listed in OWNERS (lines
"uid gid path", path relative to ROOTDIR: a tree unpacked without root
rights keeps its owners there); timestamps are zero (reproducible), and
/dev/console (char 5,1) is added: the kernel opens it before /init runs, and
an unprivileged build cannot mknod it in the tree.
"""
import os, stat, sys

out_path, root = sys.argv[1], sys.argv[2].rstrip("/")
owners = {}
if len(sys.argv) > 3:
    for line in open(sys.argv[3]):
        u, g, n = line.rstrip("\n").split(" ", 2)
        owners[n] = (int(u), int(g))
ino = [0]

def entry(f, name, mode, data=b"", rdev=(0, 0), nlink=1):
    ino[0] += 1
    nb = name.encode() + b"\0"
    uid, gid = owners.get(name, (0, 0))
    hdr = "070701" + "".join("%08X" % v for v in (
        ino[0], mode, uid, gid, nlink, 0, len(data), 0, 0, rdev[0], rdev[1], len(nb), 0))
    f.write(hdr.encode() + nb)
    f.write(b"\0" * (-(110 + len(nb)) % 4))
    f.write(data)
    f.write(b"\0" * (-len(data) % 4))

with open(out_path, "wb") as f:
    names = []
    for dp, dns, fns in os.walk(root):
        dns.sort()
        for n in sorted(dns + fns):
            names.append(os.path.relpath(os.path.join(dp, n), root))
    have_dev = False
    for rel in names:
        p = os.path.join(root, rel)
        st = os.lstat(p)
        m = st.st_mode
        if stat.S_ISLNK(m):
            entry(f, rel, m, os.readlink(p).encode())
        elif stat.S_ISDIR(m):
            entry(f, rel, m, nlink=2)
            have_dev |= rel == "dev"
        elif stat.S_ISREG(m):
            with open(p, "rb") as g:
                entry(f, rel, m, g.read())
    if not have_dev:
        entry(f, "dev", stat.S_IFDIR | 0o755, nlink=2)
    entry(f, "dev/console", stat.S_IFCHR | 0o600, rdev=(5, 1))
    entry(f, "dev/null", stat.S_IFCHR | 0o666, rdev=(1, 3))
    entry(f, "TRAILER!!!", 0)
print(out_path, len(names) + 2, "entries")
