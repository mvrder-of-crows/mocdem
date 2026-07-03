#!/usr/bin/env bash
# MoC-DEM Session Launcher — root wrapper (BUG-97 fix).
#
# All logic lives in CLI/ci/startdev.sh (committed to the git repo so CI can
# shellcheck it). This file sets MOC_DEM_ROOT and delegates there, eliminating
# the duplicate-copy problem -- edit CLI/ci/startdev.sh, never this file.
#
# Usage: source ./startdev.sh   (must be sourced, not executed, so vars/
#         functions/aliases land in your current shell)

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "startdev.sh must be sourced, not executed: run 'source ./startdev.sh'" >&2
    exit 1
fi

export MOC_DEM_ROOT
MOC_DEM_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=CLI/ci/startdev.sh
source "$MOC_DEM_ROOT/CLI/ci/startdev.sh"
