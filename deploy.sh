#!/bin/bash
# Build the web bundle and deploy it to the running EME server.
#
# The app is served from /site/finance/, so the build MUST use
# --base-href /site/finance/ — without it every asset request goes to
# the domain root and 404s, leaving a blank page.
set -euo pipefail

BASE_HREF="${BASE_HREF:-/site/finance/}"
TARGET="${TARGET:-/home/entermedia/eme-server/webapp/site/finance}"

cd "$(dirname "$0")"

if [[ ! -x "$HOME/sdks/flutter/bin/flutter" ]]; then
  echo "flutter not found at $HOME/sdks/flutter/bin" >&2
  exit 1
fi
export PATH="$HOME/sdks/flutter/bin:$PATH"

flutter build web --release --no-wasm-dry-run --base-href "$BASE_HREF"

grep -q "<base href=\"$BASE_HREF\"" build/web/index.html \
  || { echo "base href mismatch, aborting deploy" >&2; exit 1; }

rsync -a --delete build/web/ "$TARGET"/
echo "Deployed to $TARGET (base href $BASE_HREF)"
