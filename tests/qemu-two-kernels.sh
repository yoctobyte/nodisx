#!/usr/bin/env bash
# tests/qemu-two-kernels.sh WORKDIR: as qemu-alpine.sh, with KERNEL="linux rainyday"
# (tests/answers-two-kernels): the disk boots Linux (the default), then, with
# Limine's default_entry set to 2, Rainyday (RAINYDAY_ELF).
# The NIC is an e1000 throughout: Rainyday's kernel drives it (no rumpnic on
# the Alpine netboot live system to copy).
# Based on tests/qemu-alpine.sh WORKDIR: the installer end to end in QEMU (UEFI).
#  1. boot stock Alpine's netboot kernel (the live system) with an empty disk,
#     ssh in, add the disk tools, run nodisx with tests/answers-alpine;
#  2. boot the disk alone (OVMF, no kernel given) and wait for its login,
#     then ssh in and read /var/lib/nodisx/install.txt.
# Needs: qemu-system-x86_64 (KVM), OVMF, ssh, the Alpine netboot files in
# NETBOOT (vmlinuz-lts, initramfs-lts, modloop-lts) and an apkovl with sshd
# and the key in SSH_KEYFILE served at OVL_URL (an Alpine apkovl that starts sshd with that key).
# The live system's disk tools come from Alpine's packages for now; pxx's
# (tools/nodisx in pxx) replace them on the Nodisx disc.
set -euo pipefail
W=${1:?usage: $0 WORKDIR}
here=$(cd "$(dirname "$0")" && pwd)
NETBOOT=${NETBOOT:?set NETBOOT to the Alpine netboot directory}
SRV=${SRV:?set SRV to the URL serving the apkovl}
OVL_URL=${OVL_URL:-$SRV/test.apkovl.tar.gz}
SSH_KEYFILE=${SSH_KEYFILE:-$HOME/.ssh/id_ed25519}
OVMF=${OVMF:-/usr/share/OVMF/OVMF_CODE_4M.fd}
PORT=${PORT:-2299}
RAINYDAY_ELF=${RAINYDAY_ELF:?set RAINYDAY_ELF to a rainyday.elf}
mkdir -p "$W"; W=$(cd "$W" && pwd)
ssh_() { ssh -q -p "$PORT" -o ConnectTimeout=5 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
  -o IdentitiesOnly=yes -i "$SSH_KEYFILE" root@127.0.0.1 "$@"; }
wait_ssh() { local i; for i in $(seq 1 "$1"); do ssh_ true 2>/dev/null && return 0; sleep 3; done; return 1; }
qpid=
stop() { if [[ -n $qpid ]]; then kill "$qpid" 2>/dev/null || true; wait "$qpid" 2>/dev/null || true; fi; qpid=; }
trap stop EXIT

rm -f "$W/disk.img" "$W/vars.fd"
qemu-img create -q -f raw "$W/disk.img" 4G
cp /usr/share/OVMF/OVMF_VARS_4M.fd "$W/vars.fd"
Q=(qemu-system-x86_64 -enable-kvm -m 2048 -smp 2 -display none
   -drive if=pflash,format=raw,readonly=on,file="$OVMF" -drive if=pflash,format=raw,file="$W/vars.fd"
   -drive file="$W/disk.img",if=virtio,format=raw
   -nic user,model=e1000,hostfwd=tcp:127.0.0.1:$PORT-:22)

echo "== 1. live system (Alpine netboot) + nodisx"
nice -n 10 "${Q[@]}" -serial file:"$W/live.log" -kernel "$NETBOOT/vmlinuz-lts" -initrd "$NETBOOT/initramfs-lts" \
  -append "console=ttyS0 ip=dhcp modules=loop,squashfs alpine_repo=http://dl-cdn.alpinelinux.org/alpine/v3.24/main modloop=$SRV/modloop-lts apkovl=$OVL_URL" &
qpid=$!
wait_ssh 60 || { tail -20 "$W/live.log"; echo "FAIL: no ssh into the live system"; exit 1; }
ssh_ 'apk add -q sfdisk e2fsprogs dosfstools blkid'
key=$(cat "$SSH_KEYFILE.pub")
sed "s|^SSH_KEY=.*|SSH_KEY=\"$key\"|" "$here/answers-two-kernels" > "$W/answers"
scp -q -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o IdentitiesOnly=yes -i "$SSH_KEYFILE" \
  "$here/../nodisx" "$W/answers" root@127.0.0.1:/tmp/
scp -q -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o IdentitiesOnly=yes -i "$SSH_KEYFILE" \
  "$RAINYDAY_ELF" root@127.0.0.1:/tmp/rainyday.elf
set +e
ssh_ 'sh /tmp/nodisx --answers=/tmp/answers; echo "nodisx exit $?"' 2>&1 | tee "$W/install.log"
set -e
rc=$(sed -n 's/^nodisx exit //p' "$W/install.log" | tail -1)
ssh_ poweroff || true; sleep 3; stop
[[ $rc == 0 ]] || { echo "FAIL: nodisx exit $rc"; exit 1; }

echo "== 2. the installed disk alone: Linux"
nice -n 10 "${Q[@]}" -serial file:"$W/disk.log" &
qpid=$!
wait_ssh 60 || { tail -30 "$W/disk.log"; echo "FAIL: no ssh into the installed system"; exit 1; }
ssh_ 'uname -sr; cat /etc/hostname; grep -e " / " -e " /boot " /proc/mounts; head -6 /var/lib/nodisx/install.txt; cat /boot/limine.conf' | tee "$W/check.log"
grep -q '^Linux' "$W/check.log" || { echo "FAIL: not Linux"; exit 1; }
ssh_ 'sed -i "s/^timeout: 3$/timeout: 3\ndefault_entry: 2/" /boot/limine.conf; sync; poweroff' || true; sleep 5; stop

echo "== 3. the installed disk alone: Rainyday (default_entry: 2)"
nice -n 10 "${Q[@]}" -serial file:"$W/disk-rainyday.log" &
qpid=$!
wait_ssh 60 || { tail -40 "$W/disk-rainyday.log"; echo "FAIL: no ssh into Rainyday"; exit 1; }
ssh_ 'uname -sr; cat /proc/cmdline; cat /etc/hostname; grep " / " /proc/mounts; ps | head -20' | tee "$W/check-rainyday.log"
grep -q nodisx.kernel=rainyday "$W/check-rainyday.log" || { echo "FAIL: not Rainyday"; exit 1; }
ssh_ poweroff || true; sleep 3; stop
echo "PASS"
