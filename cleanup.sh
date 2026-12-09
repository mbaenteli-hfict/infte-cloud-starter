#!/usr/bin/env bash
# =============================================================================
# cleanup.sh – alles wieder löschen (gleicher Tag, 5 Minuten)
#
#   GRUPPE=07 bash cleanup.sh
#
# Löscht die Ressourcengruppe rg-infte-gXX (Registry, Container App, Umgebung,
# Log Analytics) und die App-Registrierung gh-deploy-rg-infte-gXX.
# =============================================================================
set -euo pipefail

if [[ -z "${GRUPPE:-}" ]]; then read -rp "Gruppennummer (z. B. 07): " GRUPPE; fi
GRUPPE=$(printf '%s' "$GRUPPE" | tr -cd '0-9')
[[ -n "$GRUPPE" ]] || { echo "Gruppennummer fehlt."; exit 1; }
GRUPPE=$(printf '%02d' "$((10#$GRUPPE))")
RG="rg-infte-g${GRUPPE}"
SP_NAME="gh-deploy-${RG}"

echo "Gelöscht werden:"
echo "  - Ressourcengruppe  $RG (mit allem darin)"
echo "  - App-Registrierung $SP_NAME"
read -rp "Wirklich löschen? Zum Bestätigen den Namen der Ressourcengruppe eintippen: " CONFIRM
[[ "$CONFIRM" == "$RG" ]] || { echo "Abgebrochen."; exit 1; }

if az group show -n "$RG" -o none 2>/dev/null; then
  az group delete -n "$RG" --yes --no-wait
  echo "✓ Löschung von $RG gestartet (dauert einige Minuten)."
else
  echo "• $RG existiert nicht (mehr)."
fi

CLIENT_ID=$(az ad app list --display-name "$SP_NAME" --query "[0].appId" -o tsv 2>/dev/null || true)
if [[ -n "$CLIENT_ID" ]]; then
  az ad app delete --id "$CLIENT_ID"
  echo "✓ App-Registrierung $SP_NAME gelöscht (inkl. Verbundanmeldeinformation)."
else
  echo "• Keine App-Registrierung $SP_NAME gefunden."
fi

cat <<EOF

Noch von Hand erledigen:
  1. GitHub → Settings → Secrets and variables → Actions: Secrets entfernen
  2. Repo archivieren oder auf privat stellen (Settings → General)
  3. Morgen: Portal → Ressourcengruppen leer? Screenshot in den Gruppenordner (Google Drive)
  4. Cost Management prüfen (Kosten erscheinen zeitverzögert)
EOF
