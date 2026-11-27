#!/usr/bin/env bash
# Runs the integration_test suite on the running Android emulator while
# recording the screen. Videos land in build/automation/.
#
# `screenrecord` stops after at most 180 s, so recording runs in a loop of
# segments until the tests finish.
set -euo pipefail

out_dir=build/automation
mkdir -p "$out_dir"
rm -f "$out_dir/.stop"
adb shell 'rm -f /sdcard/automation-*.mp4' || true

(
  i=0
  while [ ! -f "$out_dir/.stop" ]; do
    i=$((i + 1))
    if ! adb shell screenrecord --bit-rate 4000000 --time-limit 180 \
      "/sdcard/automation-$(printf '%02d' "$i").mp4"; then
      sleep 1 # avoid a busy loop when screenrecord fails at once
    fi
  done
) &
recorder=$!

set +e
flutter test integration_test --flavor dev
status=$?
set -e

# Let the last frames reach the video, then stop recording.
sleep 2
touch "$out_dir/.stop"
adb shell 'pkill -INT screenrecord' || true
wait "$recorder" || true
sleep 2

for file in $(adb shell 'ls /sdcard/automation-*.mp4' 2>/dev/null | tr -d '\r'); do
  adb pull "$file" "$out_dir/" || true
done
rm -f "$out_dir/.stop"
ls -l "$out_dir"

# Every PR must carry a video: passing tests without one is a failure.
if [ "$status" -eq 0 ] && ! ls "$out_dir"/*.mp4 >/dev/null 2>&1; then
  echo 'Tests passed but no screen recording was pulled.' >&2
  exit 1
fi

exit "$status"
