#!/bin/sh
# usage: build.sh STYLE DRY route_file > out.lua
sed -e "s/__STYLE__/$1/" -e "s/__DRY__/$2/" "$(dirname "$0")/runner_head.lua" | grep -v '^--'
grep -v '^--' "$3"
