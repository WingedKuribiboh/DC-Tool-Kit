#!/bin/bash
# Builds "Browser Health.exe" (macOS/Linux; needs mono: brew install mono). The top-level build.sh packs it
# into programs\BrowserHealth\. Usage: build.sh [output.exe]   (default: dist/build/Browser Health.exe)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="${1:-$here/../../dist/build/Browser Health.exe}"
mkdir -p "$(dirname "$out")"
csc -nologo -langversion:5 -target:winexe -platform:anycpu -optimize+ -out:"$out" \
    -win32manifest:"$here/app.manifest" -win32icon:"$here/../Icon/DCToolKit.ico" \
    -r:System.dll -r:System.Core.dll -r:System.Drawing.dll -r:System.Windows.Forms.dll \
    "$here/Core.cs" "$here/BrowserHealth.cs"
echo "Built $out"
