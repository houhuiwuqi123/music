#!/usr/bin/env bash
# Run as the node operator. Keep the moderation directory outside the web root.
set -eu
umask 077
cd "${MODERATION_DIR:-./state}"
case "${1:-}" in
  list) if [[ -d pending ]]; then find pending -type f -name '*.jpg'; fi ;;
  approve|reject)
    file=${2:-}
    [[ "$file" =~ ^pending/[[:alnum:]]+-([a-f0-9]{64})\.jpg$ && -f "$file" && ! -L "$file" ]] || exit 2
    key=${BASH_REMATCH[1]}
    if [[ "$1" == approve ]]; then
      mkdir -p approved
      touch "approved/$key.ok"
      echo "Approved digest $key"
    fi
    rm -- "$file" ;;
  revoke)
    [[ "${2:-}" =~ ^[a-f0-9]{64}$ ]] || exit 2
    rm -- "approved/$2.ok" ;;
  *) echo "Usage: $0 list | approve pending/file.jpg | reject pending/file.jpg | revoke digest" >&2; exit 2 ;;
esac
