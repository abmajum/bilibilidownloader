#!/usr/bin/env bash
set -euo pipefail

Xvfb "$DISPLAY" -screen 0 "${SCREEN_RESOLUTION:-1600x900x24}" \
  -ac +extension GLX +render -noreset &
xvfb_pid=$!

cleanup() {
  for pid in "${app_pid:-}" "${websockify_pid:-}" "${vnc_pid:-}" "$xvfb_pid"; do
    if [[ -n "$pid" ]]; then
      kill "$pid" 2>/dev/null || true
    fi
  done
}
trap cleanup EXIT INT TERM

for _ in $(seq 1 50); do
  [[ -S /tmp/.X11-unix/X0 ]] && break
  sleep 0.1
done

if [[ ! -S /tmp/.X11-unix/X0 ]]; then
  echo "Xvfb did not start on $DISPLAY" >&2
  exit 1
fi

x11vnc -display "$DISPLAY" -rfbport 5900 -forever -shared -nopw \
  -listen 127.0.0.1 -quiet &
vnc_pid=$!

websockify --web=/usr/share/novnc 6080 127.0.0.1:5900 &
websockify_pid=$!

dbus-run-session -- /usr/bin/bilibili-downloader-gui &
app_pid=$!
wait "$app_pid"
