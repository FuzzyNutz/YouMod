#!/bin/bash
set -euo pipefail
scratch=$(mktemp -d)
# Unsandboxed command-line tests cannot obtain an iOS document picker grant.
sed -n '/^static NSString .*YMFolderKey/,/^@interface/p' Files/YMFolder.x |
  sed '/^@interface/d;s/\[folder startAccessingSecurityScopedResource\]/NO/;s/if (scoped) \[folder stopAccessingSecurityScopedResource\];//;s/folder = YMDefaultDestination();/folder = YMLocalDestination([NSURL fileURLWithPath:@"local"]);/' > "$scratch/folder.inc"
clang -fobjc-arc -framework Foundation -I "$scratch" Tests/Folder.m -o "$scratch/folder"
cd "$scratch"
mkdir destination
echo audio > result.m4a
echo video > result.mp4
./folder
./folder reopen
