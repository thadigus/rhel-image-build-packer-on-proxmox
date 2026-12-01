#!/usr/bin/env sh
set -eu
dir=$(dirname "$0")
key_dir=$(mktemp -d)
trap 'rm -rf "$key_dir"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
ssh-keygen -q -t ed25519 -N "" -C packer-build -f "$key_dir/build_key"
build_key=$(cat "$key_dir/build_key.pub")
packer init "$dir"
packer build -force -warn-on-undeclared-var \
  -var "ssh_private_key_file=$key_dir/build_key" \
  -var "build_key=$build_key" \
  "$@" "$dir"
