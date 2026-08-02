#!/bin/bash
# Detect clipboard content and return path(s)
TYPES=$(wl-paste --list-types 2>/dev/null)

if echo "$TYPES" | grep -q "text/uri-list"; then
    # Multiple files can be in uri-list, separated by \r\n
    wl-paste -t text/uri-list | sed 's|^file://||' | sed 's/\r//g' | grep -v '^$'
    exit 0
fi

if echo "$TYPES" | grep -qE "image/png|image/jpeg|image/webp"; then
    TYPE=$(echo "$TYPES" | grep -E "image/png|image/jpeg|image/webp" | head -n 1)
    # Extract extension from mime type (e.g. image/png -> png)
    EXT=${TYPE#*/}
    [ "$EXT" == "jpeg" ] && EXT="jpg"
    TEMP_FILE="/tmp/pasted_$(date +%s).$EXT"
    wl-paste -t "$TYPE" > "$TEMP_FILE"
    echo "$TEMP_FILE"
    exit 0
fi
