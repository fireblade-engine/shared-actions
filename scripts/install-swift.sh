#!/usr/bin/env bash
# Installs a Swift toolchain on a Linux runner with swiftly and puts it on PATH for later steps.
# The one definition of the Linux Swift install: dependency-build and the release verify job both run it.
#   install-swift.sh <swift version, e.g. 6.2>
set -eo pipefail
swift_version="${1:?usage: install-swift.sh <swift version>}"
# swiftly release, update by hand
swiftly_version=1.2.0
cd "$RUNNER_TEMP"
curl --retry 3 --retry-all-errors -fsSLO "https://download.swift.org/swiftly/linux/swiftly-$swiftly_version-$(uname -m).tar.gz"
tar zxf "swiftly-$swiftly_version-$(uname -m).tar.gz"
./swiftly init --assume-yes --skip-install --quiet-shell-followup
# shellcheck disable=SC1091 # written by swiftly init
. "${SWIFTLY_HOME_DIR:-$HOME/.local/share/swiftly}/env.sh"
swiftly install --assume-yes --use --post-install-file=post-install.sh "$swift_version"
# Stale package lists 404 on the dependencies post-install.sh installs, so refresh them first.
# post-install.sh calls apt-get itself, so the retries are set for the whole apt config.
if [ -s post-install.sh ]; then
  echo 'Acquire::Retries "3";' | sudo tee /etc/apt/apt.conf.d/80-retries >/dev/null
  sudo apt-get update -qq
  sudo bash post-install.sh
fi
echo "${SWIFTLY_BIN_DIR:-$HOME/.local/share/swiftly/bin}" >> "$GITHUB_PATH"
swift --version
