#!/usr/bin/env bash
#
# greenfield.sh — de novo pulldown of rasterx and oksvg for greenfield testing.
#
# DISCLAIMER
# ----------
# This script is a convenience for local testing only. It is not part of the
# rasterx library, it is not covered by the package tests, and it is not
# exercised by CI. It clones from the public network, runs `go mod tidy`, and
# writes files into the target directory. Review it before running it, and run
# it only against repositories and branches you trust.
#
# It is provided as-is, with no warranty of any kind, under the same terms as
# the rest of this repository. The authors are not responsible for anything it
# does to your machine, your module cache or your checkouts.
#
# WHAT IT DOES
# ------------
# Clones both repositories fresh from GitHub into a standalone folder, wires
# oksvg to build against the freshly cloned rasterx (via a go.mod replace
# directive, so no module proxy cache is involved), then builds, vets and
# tests both. Nothing outside the target folder is read or written, and the
# source repositories are never modified.
#
# Usage:
#   ./greenfield.sh [target-dir]
#
#   target-dir  where to create the tree (default: ./greenfield-<UTC timestamp>)
#
# Environment:
#   RASTERX_URL  clone URL for rasterx (default: git@github.com:srwiley/rasterx.git)
#   OKSVG_URL    clone URL for oksvg   (default: git@github.com:srwiley/oksvg.git)
#   BRANCH       branch to check out in both repos (default: master)
#
# Exit status is non-zero if any clone, build, vet or test step fails.

set -euo pipefail

RASTERX_URL="${RASTERX_URL:-git@github.com:srwiley/rasterx.git}"
OKSVG_URL="${OKSVG_URL:-git@github.com:srwiley/oksvg.git}"
BRANCH="${BRANCH:-master}"

TARGET="${1:-greenfield-$(date -u +%Y%m%dT%H%M%SZ)}"

say() { printf '\n=== %s ===\n' "$*"; }

if [ -e "$TARGET" ]; then
	echo "refusing to reuse existing path: $TARGET" >&2
	exit 1
fi

mkdir -p "$TARGET"
TARGET="$(cd "$TARGET" && pwd)"

say "target: $TARGET"

say "cloning rasterx ($BRANCH)"
git clone --branch "$BRANCH" --single-branch "$RASTERX_URL" "$TARGET/rasterx"

say "cloning oksvg ($BRANCH)"
git clone --branch "$BRANCH" --single-branch "$OKSVG_URL" "$TARGET/oksvg"

say "pinning oksvg to the freshly cloned rasterx"
cd "$TARGET/oksvg"
go mod edit -replace "github.com/srwiley/rasterx=$TARGET/rasterx"
go mod tidy

say "rasterx: build, vet, test"
cd "$TARGET/rasterx"
gofmt -l . | tee "$TARGET/rasterx-gofmt.txt"
test ! -s "$TARGET/rasterx-gofmt.txt"
go build ./...
go vet ./...
go test -count=1 ./...

say "oksvg: build, vet, test"
cd "$TARGET/oksvg"
gofmt -l . | tee "$TARGET/oksvg-gofmt.txt"
test ! -s "$TARGET/oksvg-gofmt.txt"
go build ./...
go vet ./...
go test -count=1 ./...

say "commits under test"
for repo in rasterx oksvg; do
	printf '%-8s %s\n' "$repo" "$(git -C "$TARGET/$repo" rev-parse HEAD)"
done

say "done: $TARGET"
