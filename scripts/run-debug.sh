#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

swift run controller-mapper --menu-bar --poll-gamepad --debug --use-cgs
