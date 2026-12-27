#!/usr/bin/env bash
# Runs the Pester tests on Windows from WSL. Optional argument: name of one Describe block.
here="$(cd "$(dirname "$0")" && pwd)"
runner="$(wslpath -w "$here/run.ps1")"
cd /mnt/c && exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$runner" -Name "${1:-*}"
