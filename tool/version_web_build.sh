#!/usr/bin/env bash
# Usage: version_web_build.sh build/web
#
# Copies the compiled app and its assets into a folder named after this build and
# points flutter_bootstrap.js at it. The originals stay where they were for
# browsers still holding an older flutter_bootstrap.js.
set -euo pipefail
web="$1"
id="v$(date -u +%Y%m%d%H%M%S)"

mkdir "$web/$id"
cp -r "$web"/main.dart.* "$web/assets" "$web/$id/"
sed -i "s|const build = \"\"|const build = \"$id/\"|" "$web/flutter_bootstrap.js"
grep -q "const build = \"$id/\"" "$web/flutter_bootstrap.js"
echo "Versioned web build: $id"
