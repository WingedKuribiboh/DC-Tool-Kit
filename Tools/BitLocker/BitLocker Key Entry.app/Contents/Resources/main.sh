#!/bin/bash
# Tools/ launcher (macOS): opens an app kept in the hidden programs/ folder. The toolkit root is the first
# folder above this launcher that contains programs/ (normally the drive root). Template: src/MacLaunchers.
target="programs/BitLocker/BitLocker Key Entry.app"
dir=$(cd "$(dirname "$0")/../../.." && pwd) || exit 1
while [ "$dir" != "/" ] && [ ! -d "$dir/programs" ]; do dir=$(dirname "$dir"); done
app="${dir%/}/$target"
if [ ! -d "$app" ]; then
    /usr/bin/osascript -e 'on run argv' -e 'display alert "Program not found" message (item 1 of argv)' -e 'end run' "$app" >/dev/null 2>&1
    exit 1
fi
exec /usr/bin/open "$app"
