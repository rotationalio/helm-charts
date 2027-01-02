#!/usr/bin/env bash
# Downloads the chart check tools into bin/ at pinned versions, and verifies their
# checksums. CI and local runs both use these copies.
#
# Dependabot does not update these pins. To upgrade a tool, change its version and
# the checksum of every platform, taken from the digests of its GitHub release.
set -euo pipefail

unittest=1.3.0
kubeconform=0.8.0
kube_linter=0.8.3

root="$(cd "$(dirname "$0")/.." && pwd)"
bin="$root/bin"

case "$(uname -s)/$(uname -m)" in
  Linux/x86_64)
    platform=linux-amd64
    unittest_binary=untt-linux-amd64
    kubeconform_sum=9bc2bffbf71f261128533edaf912153948b7ff238f9a531ae6d34466ec287883
    kube_linter_asset=kube-linter-linux
    kube_linter_sum=1a6d8419b11971372971fdbc22682b684ebfb7cf1c39591662d1b6ca736c41df
    ;;
  Linux/aarch64 | Linux/arm64)
    platform=linux-arm64
    unittest_binary=untt-linux-arm64
    kubeconform_sum=1f53fc8e81258197a35e8603054162a5af1de8c5af13746c71ab680d9534ed87
    kube_linter_asset=kube-linter-linux_arm64
    kube_linter_sum=802e1b09eabd08f6f0a060a6b8ab2bf7bc7e6bf4f673bb2692303704c84b3e22
    ;;
  Darwin/x86_64)
    platform=darwin-amd64
    unittest_binary=untt-macos-amd64
    kubeconform_sum=71dbc87ac9f24099a62b93570e65aa06312ba6ac8aea63b7f86e9d999edf5a92
    kube_linter_asset=kube-linter-darwin
    kube_linter_sum=c62e8af3c9df2557c7a3922119ea1b35597794737d1ccad493f63a0d66e7b8fc
    ;;
  Darwin/arm64)
    platform=darwin-arm64
    unittest_binary=untt-macos-arm64
    kubeconform_sum=f84f4dfbebf4a6b0b230385fa065a39ea35e02608c2b50d025dcf64775a69d67
    kube_linter_asset=kube-linter-darwin_arm64
    kube_linter_sum=6e3443a8ff8625a9fc31a38682c783988d7559018f7ff707a4f8c77c18c92f14
    ;;
  *)
    echo "unsupported platform: $(uname -s)/$(uname -m)" >&2
    exit 1
    ;;
esac

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# download <url> <sha256>: saves the file in $tmp and fails if it does not match.
download() {
  local file
  file="$tmp/$(basename "$1")"
  curl --fail --silent --show-error --location --retry 3 --output "$file" "$1"
  echo "$2  $file" | shasum -a 256 -c - > /dev/null
}

mkdir -p "$bin"

# helm-unittest is run directly rather than installed as a Helm plugin, which
# would change the plugin directory of whoever runs this. One archive holds the
# binaries of every platform.
download "https://github.com/helm-unittest/helm-unittest/releases/download/v$unittest/unittest-$unittest.tgz" \
  cc13dc1d4a50327f99472d9b058dda56024aa846e418358ccdf7d740fe544ed6
tar -xzf "$tmp/unittest-$unittest.tgz" -C "$tmp" "unittest/$unittest_binary"
mv "$tmp/unittest/$unittest_binary" "$bin/helm-unittest"

download "https://github.com/yannh/kubeconform/releases/download/v$kubeconform/kubeconform-$platform.tar.gz" \
  "$kubeconform_sum"
tar -xzf "$tmp/kubeconform-$platform.tar.gz" -C "$bin" kubeconform

download "https://github.com/stackrox/kube-linter/releases/download/v$kube_linter/$kube_linter_asset.tar.gz" \
  "$kube_linter_sum"
tar -xzf "$tmp/$kube_linter_asset.tar.gz" -C "$bin" kube-linter

echo "installed helm-unittest $unittest, kubeconform $kubeconform and kube-linter $kube_linter in bin/"
