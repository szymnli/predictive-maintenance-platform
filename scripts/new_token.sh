#!/bin/bash
set -euo pipefail

if [[ $# -ne 2 || ! "$2" =~ ^(writer|reader)$ ]]; then
  echo "Usage: $0 <client_name> <writer|reader>" >&2
  exit 1
fi

name="$1"
role="$2"

umask 077
mkdir -p secrets

token=$(openssl rand -hex 32)
printf '%s' "$token" > "secrets/${name}.token"

hash=$(printf '%s' "$token" | sha256sum | cut -d' ' -f1)
echo "${name}:${role}:${hash}"
