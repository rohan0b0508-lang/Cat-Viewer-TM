#!/bin/bash
cd "$(dirname "$0")"
python3 tools/convert_gifs.py assets CatFrames
status=$?
if [ "$status" -ne 0 ]; then
  echo "GIF import failed. Check the error above."
fi
read -r -p "Press Enter to close this window. "
exit "$status"
