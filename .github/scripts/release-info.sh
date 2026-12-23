#!/usr/bin/env bash
# Liest die Version aus der .toc und legt release-notes.md für CurseForge an.
# Bei einem Release (RELEASE_TAG gesetzt) muss der Tag zur Version passen.
set -euo pipefail

version=$(sed -n 's/^## Version:[[:space:]]*//p' "$ADDON/$ADDON.toc" | tr -d '\r')
if ! [[ $version =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
  echo "::error::Keine gültige Version in $ADDON.toc gefunden: '$version'"
  exit 1
fi

if [[ -n ${RELEASE_TAG:-} && $RELEASE_TAG != "v$version" ]]; then
  echo "::error::Der Tag '$RELEASE_TAG' passt nicht zur Version $version in $ADDON.toc. Erwartet wird 'v$version'. Es wurde nichts hochgeladen."
  exit 1
fi

# Der Text des Releases geht vor. Ohne Text gilt der Abschnitt aus CHANGELOG.md.
if [[ ${RELEASE_BODY:-} =~ [^[:space:]] ]]; then
  printf '%s\n' "$RELEASE_BODY" | tr -d '\r' > release-notes.md
else
  awk -v kopf="## $version" '
    { sub(/\r$/, "") }
    /^## / { an = ($0 == kopf || index($0, kopf " (") == 1) }
    an
  ' CHANGELOG.md > release-notes.md
fi

if ! grep -q '[^[:space:]]' release-notes.md; then
  echo "::error::Kein Änderungstext für $version: weder im Release noch in CHANGELOG.md."
  exit 1
fi

echo "version=$version" >> "$GITHUB_OUTPUT"
