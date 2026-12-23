#!/usr/bin/env bash
set -eu
cd "$VM_DIR"
if test -f vm.pid; then
  pid=$(cat vm.pid)
  if [[ "$(readlink /proc/"$pid"/cwd || true)" == "$VM_DIR" ]] && grep -aq qemu-system "/proc/$pid/cmdline"; then
    kill -TERM "$pid"
  fi
fi
echo 'Disk retained in VM directory.'
