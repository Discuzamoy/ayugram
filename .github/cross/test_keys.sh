#!/bin/bash
# Makes update keys that nobody trusts, to try the Packer without the real ones: test_keys.sh <folder>
set -euo pipefail

mkdir -p "$1"
cd "$1"
openssl genpkey -algorithm ed25519 -out root.pem
openssl pkey -in root.pem -pubout -out root-public.pem
openssl genpkey -algorithm ed25519 -out channel.pem
public="$(openssl pkey -in channel.pem -pubout -outform DER | tail -c 32 | base64 | tr '+/' '-_' | tr -d '=')"
now="$(date +%s)"
printf '{"format":1,"manifest_version":1,"issued":%s,"expires":%s,"keys":[{"id":"test","alg":"Ed25519","x":"%s"}],"channels":{"stable":[["test"]]},"revoked":[]}' \
	"$now" $((now + 86400 * 365)) "$public" > manifest.min.json
openssl pkeyutl -sign -inkey root.pem -rawin -in manifest.min.json -out manifest.sig
