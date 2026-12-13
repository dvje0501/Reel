#!/usr/bin/env bash
set -euo pipefail
bash -n Reel.command
python3 tests/test_reel.py -v
