#!/usr/bin/env bash
# Step 1 (once), without Vivado: write the openTPU image (prebuilt/sqrl-fk35/r16) to an FK35's flash with
# openFPGALoader over the card's built-in JTAG (a micro-USB cable from the card's USB port to the PC).
# Needs an openFPGALoader that knows the board: bash boards/sqrl-fk/openfpgaloader/build.sh (once).
#   bash boards/sqrl-fk/linux/1-flash-fk35-openfpgaloader.sh                  flash the FK35 on USB
#   bash boards/sqrl-fk/linux/1-flash-fk35-openfpgaloader.sh --serial <S>     pick one of several cards (USB serial)
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
flash_ofl sqrl_fk35 xcvu35p-fsvh2104 "$REPO/prebuilt/sqrl-fk35/r16" "$@"
