#!/usr/bin/env bash
# Moves every source map out of build/web into build/web-sourcemaps, so the
# web build that is uploaded or deployed never contains them.
set -euo pipefail

mkdir -p build/web-sourcemaps
cd build/web
find . -name '*.map' -print0 | while IFS= read -r -d '' file; do
  mkdir -p "../web-sourcemaps/$(dirname "$file")"
  mv "$file" "../web-sourcemaps/$file"
done
if find . -name '*.map' | grep -q .; then
  echo 'Source maps left in build/web' >&2
  exit 1
fi
