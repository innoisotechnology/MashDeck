#!/bin/sh
set -euo pipefail

swift build
swift run controller-mapper --menu-bar --debug --poll-gamepad --open-mappings --open-mappings-tab radial --open-mappings-delay 0.5
