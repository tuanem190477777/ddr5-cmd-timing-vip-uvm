#!/usr/bin/env bash
# Usage: bash run_xrun.sh [traffic|limit|state|random|full] [seed] [speed] [more xrun options]
# Example: bash run_xrun.sh random 5 6400 +NUM_ITEMS=40000
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

TEST="${1:-full}"
SEED="${2:-1}"
SPEED="${3:-4800}"

xrun -64bit -sv -uvm -uvmhome CDNS-1.2 -access +rw -timescale 1ns/1ps \
  -coverage functional -covoverwrite \
  -svseed "$SEED" -f filelist.f -top tb_top \
  +UVM_TESTNAME="ddr5_${TEST}_test" +SPEED="$SPEED" \
  -l "${TEST}_${SPEED}_${SEED}.log" "${@:4}"
