#!/usr/bin/env bash
# iso/build.sh [--sources=fetch|all] [--work=DIR] [--out=FILE] [--jobs=N]
#
# The Nodisx release ISO (docs/DESIGN.md, "The Frankenstein principle";
# tickets 0002-0005). It ships three projects as binaries, plus the boot
# loader, each with its source on the disc:
#   pxx        the compiler, from its pinned source (seeded by its own pinned
#              stable binary, as pxx's README says)
#   Rainyday   the kernel (MIT core) and usbhid, both compiled by pxx
#   busybox    compiled by pxx through pxx's tools/nodisx/busybox recipe
#   Limine     the boot loader: the release's signed binaries (limine tool by pxx)
# Everything else is built on the target after the user's yes.
#
# --sources=fetch (minimal, CD): the recipes only; the installer fetches.
# --sources=all   (full, DVD):   every pinned source under /sources too.
# Volume label NODISX. Boot menu (Limine, BIOS and UEFI): Install,
# Licence-failsafe.
#
# Build host: git, make, curl, sha256sum, xorriso, python3, gcc (only for
# the busybox recipe's host-side generators, record.sh). PXX_SRC=DIR or
# RAINYDAY_SRC=DIR: an existing checkout at the pinned commit (no clone).
set -euo pipefail
NX=$(cd "$(dirname "$0")/.." && pwd)
. "$NX/iso/pins.lock"
SOURCES=fetch WORK=$NX/work/iso OUT= JOBS=${JOBS:-4}
for a in "$@"; do
  case $a in
    --sources=*) SOURCES=${a#*=} ;;
    --work=*) WORK=${a#*=} ;;
    --out=*) OUT=${a#*=} ;;
    --jobs=*) JOBS=${a#*=} ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) echo "iso/build.sh: unknown option $a" >&2; exit 2 ;;
  esac
done
case $SOURCES in fetch) ED=minimal ;; all) ED=full ;; *) echo "--sources=fetch|all" >&2; exit 2 ;; esac
mkdir -p "$WORK"; WORK=$(cd "$WORK" && pwd -P)
OUT=${OUT:-$NX/out/nodisx-$ED-x86_64.iso}
say() { printf '\033[1mnodisx-iso:\033[0m %s\n' "$*" >&2; }
die() { say "error: $*"; exit 1; }
for t in git make curl sha256sum xorriso python3 gcc; do command -v $t >/dev/null || die "the build host needs $t"; done

# --- sources of the three projects ------------------------------------------
git_at() {   # REPO DIR COMMIT
  if [[ ! -d $2/.git ]]; then git clone -q "$1" "$2"; fi
  git -C "$2" cat-file -e "$3^{commit}" 2>/dev/null || git -C "$2" fetch -q origin
  git -C "$2" checkout -q --detach "$3"
}
PXXDIR=${PXX_SRC:-$WORK/src/pxx}
RDDIR=${RAINYDAY_SRC:-$WORK/src/rainyday}
[[ -n ${PXX_SRC:-} ]] || git_at "$PXX_REPO" "$PXXDIR" "$PXX_COMMIT"
[[ -n ${RAINYDAY_SRC:-} ]] || git_at "$RAINYDAY_REPO" "$RDDIR" "$RAINYDAY_COMMIT"
pxxrev=$(git -C "$PXXDIR" rev-parse --short=10 HEAD)
rdrev=$(git -C "$RDDIR" rev-parse --short=7 HEAD)
[[ $pxxrev == ${PXX_COMMIT}* || ${PXX_COMMIT} == ${pxxrev}* ]] || die "pxx at $pxxrev, pins.lock says $PXX_COMMIT"
[[ $rdrev == ${RAINYDAY_COMMIT}* || ${RAINYDAY_COMMIT} == ${rdrev}* ]] || die "Rainyday at $rdrev, pins.lock says $RAINYDAY_COMMIT"

# --- pxx ----------------------------------------------------------------------
PXXC=$PXXDIR/compiler/pascal26
if [[ ! -f $WORK/stamp.pxx.$pxxrev ]]; then
  say "pxx $pxxrev: from source"
  ( cd "$PXXDIR" && cp stable_linux_amd64/default/pinned compiler/pascal26 && rm -f compiler/.pascal26.fixedpoint \
      && nice make -j"$JOBS" ) > "$WORK/pxx.log" 2>&1 || { tail -20 "$WORK/pxx.log"; die "pxx failed (log: $WORK/pxx.log)"; }
  touch "$WORK/stamp.pxx.$pxxrev"
fi

# --- Rainyday: the kernel and usbhid, by pxx ------------------------------------
B=$WORK/bin; mkdir -p "$B"
if [[ ! -f $WORK/stamp.rainyday.$rdrev.$pxxrev ]]; then
  say "Rainyday $rdrev: kernel by pxx"
  nice make -C "$RDDIR/kernel" TOOLCHAIN=pxx PXX="$PXXC" -j"$JOBS" > "$WORK/rainyday.log" 2>&1 \
    || { tail -20 "$WORK/rainyday.log"; die "Rainyday kernel failed (log: $WORK/rainyday.log)"; }
  cp "$RDDIR/kernel/build/pxx/rainyday.elf" "$B/rainyday.elf"
  say "Rainyday $rdrev: usbhid by pxx"
  nice make -C "$RDDIR/drivers" PXX="$PXXC" -j"$JOBS" build-pxx/usbhid > "$WORK/usbhid.log" 2>&1 \
    || { tail -20 "$WORK/usbhid.log"; die "usbhid failed (log: $WORK/usbhid.log)"; }
  cp "$RDDIR/drivers/build-pxx/usbhid" "$B/usbhid"
  touch "$WORK/stamp.rainyday.$rdrev.$pxxrev"
fi

# --- busybox and Limine: pxx's tools/nodisx recipes, run here -------------------
N=$PXXDIR/tools/nodisx
export NODISX_WORK=$WORK/nodisx; mkdir -p "$NODISX_WORK"
for t in busybox limine; do
  [[ -f $WORK/stamp.$t.$pxxrev ]] && continue
  say "$t: recipe (pxx $pxxrev)"
  { "$N/$t/record.sh" && rm -rf "$WORK/onsite-$t" "$WORK/inst-$t" \
      && DL=$NODISX_WORK/dl PXX=$PXXC JOBS=$JOBS RECIPE=$NODISX_WORK/recipe/$t \
         sh "$NODISX_WORK/recipe/$t/onsite.sh" "$WORK/onsite-$t" "$WORK/inst-$t"; } > "$WORK/$t.log" 2>&1 \
    || { tail -20 "$WORK/$t.log"; die "$t failed (log: $WORK/$t.log)"; }
  touch "$WORK/stamp.$t.$pxxrev"
done

# --- the live root ----------------------------------------------------------------
R=$WORK/root; rm -rf "$R"
mkdir -p "$R"/{bin,usr/bin,usr/sbin,proc,sys,dev,tmp,run,root,var/empty,etc,mnt,usr/share/nodisx/licences,usr/share/udhcpc}
ln -s bin "$R/sbin"
install -m 755 "$WORK/inst-busybox/bin/busybox" "$R/bin/busybox"
for a in $("$R/bin/busybox" --list); do [[ -e $R/bin/$a ]] || ln -s busybox "$R/bin/$a"; done
install -m 755 "$NX/iso/live/init" "$R/init"
install -m 755 "$NX/nodisx" "$R/usr/sbin/nodisx"
cat > "$R/etc/profile" <<'EOF'
export PATH=/sbin:/bin:/usr/sbin:/usr/bin:/opt/pxx/bin
export HOME=/root PXX_HOME=/opt/pxx PS1='nodisx# '
EOF
printf 'root:x:0:0:root:/root:/bin/sh\ndrv-usb:x:150:150:USB driver:/var/empty:/sbin/nologin\n' > "$R/etc/passwd"
printf 'root:x:0:\ndrv-usb:x:150:\n' > "$R/etc/group"
printf 'root::0:::::\ndrv-usb:!::0:::::\n' > "$R/etc/shadow"; chmod 600 "$R/etc/shadow"
echo nodisx > "$R/etc/hostname"
cat > "$R/usr/share/udhcpc/default.script" <<'EOF'
#!/bin/sh
# udhcpc: configure the interface from the lease
case $1 in
  deconfig) ip addr flush dev "$interface" 2>/dev/null; ip link set "$interface" up ;;
  bound|renew)
    ip addr flush dev "$interface" 2>/dev/null
    ip addr add "$ip/${mask:-24}" dev "$interface"
    [ -n "$router" ] && { ip route del default 2>/dev/null; for r in $router; do ip route add default via "$r" dev "$interface"; break; done; }
    : > /etc/resolv.conf; for d in $dns; do echo "nameserver $d" >> /etc/resolv.conf; done ;;
esac
exit 0
EOF
chmod 755 "$R/usr/share/udhcpc/default.script"
# usbhid: Rainyday's USB driver process (keyboards, mice, sticks, CDC-ECM)
install -m 755 "$B/usbhid" "$R/usr/sbin/usbhid"
for i in 1 2 3 4 5 6 7 8; do ln -sf usbhid "$R/usr/sbin/usbhid.$i"; done
# pxx: the compiler and the trees it reads
P=$R/opt/pxx; mkdir -p "$P/compiler" "$P/lib" "$P/bin"
install -m 755 "$PXXC" "$P/compiler/pascal26"
cp -r "$PXXDIR/compiler/builtin" "$P/compiler/"
for d in rtl asmcore crtl; do cp -r "$PXXDIR/lib/$d" "$P/lib/"; done
for n in pascal26 pxx; do printf '#!/bin/sh\nexec /opt/pxx/compiler/pascal26 "$@"\n' > "$P/bin/$n"; chmod 755 "$P/bin/$n"; done
# licences of what ships
L=$R/usr/share/nodisx/licences
cp "$RDDIR/LICENSE" "$L/rainyday.LICENSE" 2>/dev/null || true
cp "$RDDIR/NOTICE" "$L/rainyday.NOTICE" 2>/dev/null || true
cp "$PXXDIR/LICENSE" "$L/pxx.LICENSE" 2>/dev/null || true
cp "$WORK/onsite-busybox/src/LICENSE" "$L/busybox.LICENSE" 2>/dev/null || true
cp "$WORK/inst-limine/share/doc/limine/LICENSE" "$L/limine.LICENSE"
cp "$WORK/inst-limine/share/doc/limine/3RDPARTY.md" "$L/limine.3RDPARTY.md"
cat > "$R/usr/share/nodisx/notice.txt" <<EOF

  Nodisx ($ED edition): pxx $pxxrev, Rainyday $rdrev, busybox, Limine.
  Everything else is built on this machine from source, after your yes.

EOF
python3 -I "$NX/iso/mkcpio.py" "$WORK/initrd.cpio" "$R" >&2

# --- the disc ----------------------------------------------------------------------
I=$WORK/iso; rm -rf "$I"; mkdir -p "$I/boot/limine" "$I/EFI/BOOT" "$I/sources"
cp "$B/rainyday.elf" "$I/boot/rainyday.elf"
cp "$WORK/initrd.cpio" "$I/boot/initrd"
LS=$WORK/inst-limine/share/limine
cp "$LS/limine-bios.sys" "$LS/limine-bios-cd.bin" "$LS/limine-uefi-cd.bin" "$I/boot/limine/"
cp "$LS/BOOTX64.EFI" "$LS/BOOTIA32.EFI" "$I/EFI/BOOT/"
gate="vfio-pci.ids=ffffffff:ffffffff:ffffffff:ffffffff:0c0330:ffffff,ffffffff:ffffffff:ffffffff:ffffffff:0c0320:ffffff,ffffffff:ffffffff:ffffffff:ffffffff:0c0310:ffffff,ffffffff:ffffffff:ffffffff:ffffffff:0c0300:ffffff"
cat > "$I/boot/limine/limine.conf" <<EOF
# Nodisx ($ED edition)
timeout: ${NODISX_TIMEOUT:-5}
default_entry: ${NODISX_DEFAULT_ENTRY:-1}

/Install (Rainyday)
    protocol: multiboot2
    path: boot():/boot/rainyday.elf
    cmdline: nodisx.kernel=rainyday nodisx.mode=install $gate${NODISX_CMDLINE:+ $NODISX_CMDLINE}
    module_path: boot():/boot/initrd
    module_string: initrd

/Licence-failsafe (Rainyday, shipped binaries only)
    protocol: multiboot2
    path: boot():/boot/rainyday.elf
    cmdline: nodisx.kernel=rainyday nodisx.mode=failsafe $gate
    module_path: boot():/boot/initrd
    module_string: initrd
EOF
# the shipped projects' sources, always (the rule: each binary with its source)
S=$I/sources; mkdir -p "$S/shipped"
git -C "$PXXDIR" archive --prefix=pxx/ -o "$S/shipped/pxx-$pxxrev.tar" HEAD
git -C "$RDDIR" archive --prefix=rainyday/ -o "$S/shipped/rainyday-$rdrev.tar" HEAD
cp "$NODISX_WORK"/dl/busybox-* "$NODISX_WORK"/dl/limine-* "$S/shipped/"
# the recipes (both editions); --sources=all: every pinned source too
cp -r "$NODISX_WORK/recipe" "$S/recipe"
if [[ $SOURCES == all ]]; then
  say "sources: every pinned source (pxx tools/nodisx/sources.lock)"
  mkdir -p "$S/dl"
  while read -r f sum url; do
    [[ -z $f || $f == \#* ]] && continue
    [[ -f $NODISX_WORK/dl/$f ]] || ( cd "$N" && ./fetch.sh "$f" > /dev/null ) || die "fetch $f failed"
    cp "$NODISX_WORK/dl/$f" "$S/dl/$f"
  done < "$N/sources.lock"
  cp "$N/sources.lock" "$S/sources.lock"
fi
( cd "$S" && find . -type f ! -name SHA256SUMS | sort | xargs sha256sum ) > "$S/SHA256SUMS"
mkdir -p "$(dirname "$OUT")"
xorriso -as mkisofs -V NODISX -R -r -J \
  -b boot/limine/limine-bios-cd.bin -no-emul-boot -boot-load-size 4 -boot-info-table \
  -hfsplus -apm-block-size 2048 \
  --efi-boot boot/limine/limine-uefi-cd.bin -efi-boot-part --efi-boot-image --protective-msdos-label \
  "$I" -o "$OUT" > "$WORK/xorriso.log" 2>&1 || { tail -20 "$WORK/xorriso.log"; die "xorriso failed"; }
"$WORK/inst-limine/bin/limine" bios-install "$OUT" > "$WORK/limine-install.log" 2>&1 \
  || { cat "$WORK/limine-install.log"; die "limine bios-install failed"; }
ls -l "$OUT" >&2
say "done: $OUT ($ED edition)"
