#!/bin/sh

set -eu
: "${1:?Usage: sh $0 <folder> [output.zip]}"
folder=${1%/}
output=${2:-$folder.zip}
case $output in /*) ;; *) output=$PWD/$output ;; esac

cd "$(dirname "$folder")"
folder=$(basename "$folder")
if [ ! -d "$folder" ]; then
    echo "Folder not found: $folder" >&2
    exit 1
fi
rm -f "$output"
if command -v zip >/dev/null 2>&1; then
    zip -r "$output" "$folder"
else
    export PACKAGE_DIR=$(cygpath -aw "$folder")
    export PACKAGE_ZIP=$(cygpath -aw "$output")
    powershell.exe -NoProfile -Command '
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::CreateFromDirectory($env:PACKAGE_DIR, $env:PACKAGE_ZIP, [IO.Compression.CompressionLevel]::Optimal, $true)
    '
fi
