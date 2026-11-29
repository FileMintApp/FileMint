#!/bin/bash
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/filedraw-model.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
xcrun swiftc -swift-version 5 -module-cache-path "$scratch/modules" "$here/../SampleBrowser.swift" \
    "$here/../Preview.swift" "$here/main.swift" -o "$scratch/check"
"$scratch/check" "$scratch"
