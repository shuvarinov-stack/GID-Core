#!/usr/bin/env bash
# Build the GIT experimental core from a pinned, attributed upstream release.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tag=v1.19.34
version=GIT-0.1.0-mihomo-v1.19.34
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$root/dist"
git clone --depth 1 --branch "$tag" https://github.com/MetaCubeX/mihomo.git "$work/upstream"
cd "$work/upstream"
commit="$(git rev-parse HEAD)"
case "$commit" in
  0455d0d*) ;;
  *) echo "Unexpected upstream commit: $commit" >&2; exit 1 ;;
esac
grep -Fxq 'module github.com/metacubex/mihomo' go.mod
go mod download
export CGO_ENABLED=0 GOOS=linux GOAMD64=v1
flags="-s -w -X github.com/metacubex/mihomo/constant.Version=$version -X github.com/metacubex/mihomo/constant.MihomoName=GIT"
for arch in amd64 arm64; do
  GOARCH="$arch" go build -mod=readonly -tags with_gvisor -trimpath -ldflags "$flags" -o "$root/dist/git-core-linux-$arch" .
done
git archive --format=tar.gz --prefix=mihomo-source/ -o "$root/dist/upstream-source-$tag.tar.gz" HEAD
cp LICENSE "$root/dist/UPSTREAM-LICENSE"
cp "$root/scripts/build-core.sh" "$root/dist/build-core.sh"
printf 'GIT version: %s\nUpstream tag: %s\nUpstream commit: %s\n' "$version" "$tag" "$commit" > "$root/dist/BUILD-INFO.txt"
go version >> "$root/dist/BUILD-INFO.txt"
cd "$root/dist"
./git-core-linux-amd64 -v
sha256sum git-core-linux-* upstream-source-*.tar.gz UPSTREAM-LICENSE build-core.sh BUILD-INFO.txt > SHA256SUMS
