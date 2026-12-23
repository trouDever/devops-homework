#!/usr/bin/env bash
set -euo pipefail
umask 077
mkdir -p "$VM_DIR"
cd "$VM_DIR"
if [[ -f vm.pid ]] && kill -0 "$(cat vm.pid)" 2>/dev/null; then
  echo 'VM already running' >&2
  exit 1
fi
ssh=2225
http=18085
ram=1024
if [[ "$ROLE" == dokku ]]; then ssh=2221; http=18001; ram=3072; fi
if [[ ! -f disk.qcow2 ]]; then
  qemu-img create -f qcow2 -F qcow2 -b "$IMAGE" disk.qcow2 12G
fi
cat >user-data <<EOF
#cloud-config
hostname: visits-$ROLE
users:
  - name: ubuntu
    groups: [sudo]
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys:
      - $PUB
ssh_pwauth: false
EOF
cloud-localds seed.img user-data
qemu-system-x86_64 -name "visits-$ROLE" -accel tcg -cpu max -smp 2 -m "$ram" \
  -drive file=disk.qcow2,if=virtio,format=qcow2 -drive file=seed.img,if=virtio,format=raw \
  -nic "user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:$ssh-:22,hostfwd=tcp:127.0.0.1:$http-:80" \
  -display none -serial file:console.log -pidfile vm.pid -daemonize
