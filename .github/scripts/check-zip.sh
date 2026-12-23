#!/usr/bin/env bash
# Die Zip muss genau den Addon-Ordner aus dem Repository enthalten, Datei für Datei gleich.
set -euo pipefail

ziel=$(mktemp -d)
unzip -q "$1" -d "$ziel"
soll=$(mktemp -d)
git archive HEAD "$ADDON" | tar -x -C "$soll"

if ! diff -r "$soll" "$ziel"; then
  echo "::error::Die Zip weicht vom Ordner $ADDON ab. Es wurde nichts hochgeladen."
  exit 1
fi
echo "Die Zip enthält genau den Ordner $ADDON."
