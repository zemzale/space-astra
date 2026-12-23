#!/usr/bin/env bash

set -euxo pipefail

cd "$(dirname "$0")"

# wgpu-native is linked statically, so the binary only needs the system GLFW.
odin build . -out:astra -o:speed
