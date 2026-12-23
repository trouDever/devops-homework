#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
role=${1:-web}
[[ $role == web || $role == dokku ]] || exit 2
base=$(realpath ../../../work)
export PATH="$HOME/.local/bin:$PATH"
mkdir -p "$HOME/.local/bin" "$HOME/.ssh"
if ! command -v terraform >/dev/null; then
  unzip -p "$base/linux.zip" terraform > "$HOME/.local/bin/terraform"
  chmod 755 "$HOME/.local/bin/terraform"
fi
key="$HOME/.ssh/visits_lab"
if [[ ! -e "$key" ]]; then ssh-keygen -q -t ed25519 -N '' -f "$key"; fi
image="$base/noble-complete.img"
qemu-img check "$image"
terraform init -input=false
terraform workspace select -or-create "$role"
terraform apply -auto-approve -var="role=$role" -var="image=$image" -var="public_key=$key.pub"
dir="$HOME/.local/share/visits-$role"
if [[ ! -f "$dir/vm.pid" ]] || ! kill -0 "$(cat "$dir/vm.pid")" 2>/dev/null; then
  IMAGE="$image" PUB="$(cat "$key.pub")" ROLE="$role" VM_DIR="$dir" bash start.sh
fi
if [[ $role == web ]]; then
  extra=()
  if [[ -f "$base/debs.json" ]]; then
    extra=(-e "@$base/debs.json")
  fi
  ansible-playbook -i inventory.ini nginx.yml "${extra[@]}"
  curl -fsS http://127.0.0.1:18085/
else
  ssh_opts=(-i "$key" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5 -p 2221 ubuntu@127.0.0.1)
  for n in {1..120}; do
    if ssh "${ssh_opts[@]}" true 2>/dev/null; then break; fi
    sleep 5
  done
  ssh "${ssh_opts[@]}" 'cloud-init status --wait && bash -s' < ../dokku/setup.sh
fi
