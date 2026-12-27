#!/bin/bash
set -euo pipefail
bash Tests/pivot.sh
scratch=$(mktemp -d)
# Only the Files picker can grant an iOS scope. Test the direct-access path on Mac.
sed -n '/^static NSString .*YMKey/,/^\/\/ UI/p' Files/YMFolder.x |
  sed 's/\[parent startAccessingSecurityScopedResource\]/NO/' > "$scratch/folder.inc"
clang -fobjc-arc -framework Foundation -I "$scratch" Tests/Folder.m -o "$scratch/folder"
cd "$scratch"
mkdir destination local
./folder
./folder reopen
