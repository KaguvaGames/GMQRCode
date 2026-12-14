#!/bin/bash
# Runs the demo's unattended autotest on Linux and prints its log.
#   bash tools/linux/run_linux.sh <folder with the Linux build: the program GMQRCode and assets/> [seconds=300]
# Build it in GameMaker (Create Executable, as a zip) or with Igor, and unpack it. It needs a desktop: the game opens a window.
# The log and the pictures are left in ~/.config/GMQRCode.
D="${1:?folder of the build}"; SAVE="$HOME/.config/GMQRCode"
rm -f "$SAVE"/gmqrcode_autotest_*
cd "$D" || exit 2
export DISPLAY="${DISPLAY:-:0}"
GMQRCODE_AUTOTEST=1 LD_LIBRARY_PATH="$PWD/assets:/opt/gmrunner-libs:$LD_LIBRARY_PATH" timeout -k 5 "${2:-300}" ./GMQRCode > "$SAVE.runner.log" 2>&1 </dev/null
echo "exit code: $?"
cat "$SAVE/gmqrcode_autotest_log.txt"
grep -q "done pass=[0-9]* fail=0" "$SAVE/gmqrcode_autotest_log.txt"
