#!/usr/bin/env bash
# Install an offline copy into a new absolute directory.
set -euo pipefail
umask 022
cd "$(dirname "$0")"
[[ $# == 1 && $1 == /* && $1 != */ && ! -e $1 && ! -L $1 ]] || {
    echo 'Usage: bash install.sh NEW_ABSOLUTE_DIRECTORY' >&2
    exit 64
}
[[ $(uname -sm) == 'Linux x86_64' ]]
[[ -z $(find bin stdlib -type l -print -quit) ]]
sha256sum --strict --quiet -c SHA256SUMS
parent=$(dirname "$1")
[[ -d $parent && ! -L $parent ]]
tmp=$(mktemp -d "$parent/.auglang.XXXXXXXX")
trap 'chmod -R u+w "$tmp"; rm -rf -- "$tmp"' EXIT
install -Dm755 bin/auglang bin/aug-native -t "$tmp/tool/bin/"
install -Dm755 bin/libexec/cache bin/libexec/values -t "$tmp/tool/bin/libexec/"
install -Dm644 bin/libexec/scan.o -t "$tmp/tool/bin/libexec/"
install -Dm644 LICENSE NOTICE -t "$tmp/tool/"
install -Dm644 stdlib/*.aug -t "$tmp/tool/stdlib/"
[[ $("$tmp/tool/bin/auglang" --version) == 'auglang 3.0.0' ]]
mv -Tn "$tmp/tool" "$1"
[[ ! -e $tmp/tool ]]
printf 'Installed %s/bin/auglang\n' "$1"
