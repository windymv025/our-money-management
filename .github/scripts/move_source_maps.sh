#!/usr/bin/env bash
# Moves every source map out of a web build (default build/web) into
# <build>-sourcemaps, so the web build that is uploaded or deployed never
# contains them.
set -euo pipefail

build_dir=${1:-build/web}
maps_dir="$(basename "$build_dir")-sourcemaps"
cd "$build_dir"
find . -name '*.map' -print0 | while IFS= read -r -d '' file; do
  mkdir -p "../$maps_dir/$(dirname "$file")"
  mv "$file" "../$maps_dir/$file"
done
if find . -name '*.map' | grep -q .; then
  echo "Source maps left in $build_dir" >&2
  exit 1
fi
mkdir -p "../$maps_dir"
