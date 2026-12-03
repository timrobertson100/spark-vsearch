#!/usr/bin/env bash
# Downloads a Linux x86_64 vsearch build into src/main/resources/vsearch/vsearch, so it is bundled in the
# job jar. Use the same version you benchmarked with.
#
#   VSEARCH_VERSION=2.32.0 scripts/fetch-vsearch.sh
#
# vsearch does not publish a static x86_64 build. Variants (VSEARCH_VARIANT):
#   linux-x86_64-ubi7  (default) built on a RHEL7-compatible base, old glibc -> runs on most images
#   linux-x86_64       built against a recent glibc
# See https://github.com/torognes/vsearch/releases for available versions.
set -euo pipefail

VERSION="${VSEARCH_VERSION:?set VSEARCH_VERSION, e.g. 2.32.0}"
VARIANT="${VSEARCH_VARIANT:-linux-x86_64-ubi7}"
ASSET="vsearch-${VERSION}-${VARIANT}.tar.gz"
BASE_URL="https://github.com/torognes/vsearch/releases/download/v${VERSION}"
DEST="$(cd "$(dirname "$0")/.." && pwd)/src/main/resources/vsearch"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "Downloading ${BASE_URL}/${ASSET}"
curl -fsSL "${BASE_URL}/${ASSET}" -o "$WORK/${ASSET}"

# Verify against the release's SHA256SUMS when it publishes one (newer releases do)
if curl -fsSL "${BASE_URL}/SHA256SUMS" -o "$WORK/SHA256SUMS" 2>/dev/null; then
  EXPECTED="$(awk -v a="$ASSET" '$2 == a {print $1}' "$WORK/SHA256SUMS")"
  if [ -n "$EXPECTED" ]; then
    ACTUAL="$(shasum -a 256 "$WORK/${ASSET}" | awk '{print $1}')"
    [ "$EXPECTED" = "$ACTUAL" ] || { echo "SHA256 mismatch for $ASSET" >&2; exit 1; }
    echo "SHA256 verified"
  fi
else
  echo "No SHA256SUMS published for v${VERSION}; skipping checksum verification"
fi

mkdir "$WORK/x"
tar -xzf "$WORK/${ASSET}" -C "$WORK/x"

BIN="$(find "$WORK/x" -type f -name vsearch -path '*/bin/*' | head -1)"
[ -n "$BIN" ] || { echo "vsearch binary not found in archive" >&2; exit 1; }

mkdir -p "$DEST"
cp "$BIN" "$DEST/vsearch"
chmod +x "$DEST/vsearch"
file "$DEST/vsearch" || true
echo "Installed vsearch ${VERSION} (${VARIANT}) to $DEST/vsearch"
