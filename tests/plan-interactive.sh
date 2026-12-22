#!/bin/sh
# tests/plan-interactive.sh: interactive mode, driven by a script, through
# --plan (asks everything, shows the plan, writes nothing; no root, no QEMU).
#   tests/plan-interactive.sh RAINYDAY_ELF [SOURCE_TREE]
# RAINYDAY_ELF: a rainyday.elf (iso/build.sh puts one in its work dir, bin/).
# SOURCE_TREE: pxx's on-site tree (tools/nodisx/mkiso-tree.sh); without it the
# from-source case is skipped. DISK is this machine's first disk: --plan only
# reads it (and as a user, nothing could be written anyway).
# Checks: bad answers are asked again; the answer file is mode 600 and
# takes hostile text as text; b (browse), c (choose), l (later) and n (no);
# the saved answers give the same plan unattended.
set -eu
N=$(cd "$(dirname "$0")/.." && pwd)/nodisx
RD=${1:?usage: plan-interactive.sh RAINYDAY_ELF [SOURCE_TREE]}
TREE=${2:-}
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
DISK=
for b in /sys/block/*; do
  case ${b##*/} in loop*|ram*|sr*|zram*|dm-*|md*|nbd*) continue ;; esac
  [ "$(cat "$b/size")" != 0 ] && { DISK=/dev/${b##*/}; break; }
done
[ -b "$DISK" ] || { echo "SKIP: no disk"; exit 0; }
fail() { echo "FAIL: $*"; echo "--- tty:"; tail -30 "$W/tty"; exit 1; }
run() {  # run NAME: nodisx --plan, answers from $W/in
  NODISX_TMP=$W NODISX_TTY_IN=$W/in NODISX_TTY_OUT=$W/tty NODISX_PAGER=cat \
    sh "$N" --plan > "$W/out" 2>&1 || { rc=$?; cat "$W/out"; fail "$1: nodisx exited $rc"; }
}
HOSTILE='ssh-ed25519 AAAA x"y $(touch '"$W"'/PWNED) `touch '"$W"'/PWNED2` it'"'"'s'

echo "== 1. alpine, rainyday + linux: bad answers re-asked, browse, later"
cat > "$W/in" <<EOF
/dev/nonexistent
$DISK
gentoo
alpine
hurd
rainyday linux
$RD
testhost
lots
512
$HOSTILE
htop vim
b
l
EOF
run 1
grep -q "is not a disk here" "$W/tty" || fail "bad disk not re-asked"
grep -q "(alpine or source)" "$W/tty" || fail "bad userland not re-asked"
grep -q "(linux, rainyday, or both" "$W/tty" || fail "bad kernel not re-asked"
grep -q "(a number)" "$W/tty" || fail "bad swap not re-asked"
[ "$(grep -c 'boot loader: Limine' "$W/tty")" -ge 3 ] || fail "plan not shown, then browsed (cat), then shown again"
A=$W/nodisx.answers
[ -f "$A" ] || fail "no answer file after l"
[ "$(stat -c %a "$A")" = 600 ] || fail "answer file mode $(stat -c %a "$A"), not 600"
( . "$A"; [ "$SSH_KEY" = "$HOSTILE" ] && [ "$KERNEL" = "rainyday linux" ] && [ "$SWAP_MB" = 512 ] && [ "$PACKAGES" = "htop vim" ] ) \
  || fail "answer file does not give the answers back"
[ ! -e "$W/PWNED" ] && [ ! -e "$W/PWNED2" ] || fail "answer file ran a command"
echo "ok"

echo "== 2. the saved answers, unattended: the same plan"
cp "$W/nodisx.plan" "$W/plan-interactive"
mkdir "$W/u"
NODISX_TMP=$W/u sh "$N" --plan --answers="$A" > "$W/out2" 2>&1 || { rc=$?; cat "$W/out2"; fail "--plan --answers: exit $rc"; }
[ -s "$W/u/nodisx.plan" ] || fail "the unattended run wrote no plan"
cmp -s "$W/u/nodisx.plan" "$W/plan-interactive" || fail "unattended plan differs: $(diff "$W/plan-interactive" "$W/u/nodisx.plan")"
grep -q "kernel: Rainyday" "$W/out2" && grep -q "kernel: Linux" "$W/out2" || fail "plan lacks a kernel"
echo "ok"

echo "== 3. no: stops"
printf '%s\n\n\n%s\n\n\n\n\nn\n' "$DISK" "$RD" > "$W/in"
sed -i '3s/^$/rainyday/' "$W/in"
run 3
grep -q "stopped; nothing written" "$W/out" || fail "n did not stop"
echo "ok"

if [ -n "$TREE" ]; then
  echo "== 4. source: choose leaves parts out, keeps toybox, mksh and busybox"
  cat > "$W/in" <<EOF
$DISK
source
rainyday
$RD
$TREE
pixhost
0

c
curl dropbear
Y
EOF
  run 4
  grep -q "(kept toybox" "$W/tty" && grep -q "(kept mksh" "$W/tty" && grep -q "(kept busybox" "$W/tty" || fail "needed parts not kept"
  ( . "$W/nodisx.answers"; for t in toybox mksh busybox curl dropbear; do case " $SOURCE_PARTS " in *" $t "*) ;; *) exit 1 ;; esac; done
    case " $SOURCE_PARTS " in *" e2fsprogs "*) exit 1 ;; esac ) || fail "SOURCE_PARTS not as chosen"
  grep -q "^  curl " "$W/out" && ! grep -q "^  e2fsprogs " "$W/out" || fail "the final plan is not the chosen one"
  grep -q "Extra Alpine packages" "$W/tty" && fail "source asked for Alpine packages"
  echo "ok"
fi
echo PASS
