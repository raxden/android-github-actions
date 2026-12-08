#!/usr/bin/env bash
# Removes unused preinstalled toolchains to free disk space.
#
# Env:

set -euo pipefail

echo "Before:"
df -h /

# Plain rm -rf (fast); /usr/local/lib/android (Android SDK) is intentionally kept.
sudo rm -rf \
  /usr/share/dotnet \
  /opt/ghc \
  /usr/local/.ghcup \
  /opt/hostedtoolcache/CodeQL \
  /usr/local/share/boost \
  /usr/local/share/powershell || true

echo "After:"
df -h /
