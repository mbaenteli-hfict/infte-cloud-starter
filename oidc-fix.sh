#!/usr/bin/env bash
# =============================================================================
# oidc-fix.sh – Notfallhilfe bei Fehler AADSTS700213 in «azure/login»
#
# Die Fehlermeldung in GitHub Actions nennt das Subject, das GitHub geschickt hat:
#   ... presented assertion subject 'repo:anna-muster@123/dt-app-g07@456:ref:refs/heads/main' ...
# Dieses Subject (ohne Anführungszeichen) kopieren und in der Cloud Shell ausführen:
#   GRUPPE=07 bash oidc-fix.sh 'repo:anna-muster@123/dt-app-g07@456:ref:refs/heads/main'
# Danach in GitHub: Actions → fehlgeschlagener Lauf → «Re-run all jobs».
# =============================================================================
set -euo pipefail

SUBJECT="${1:-}"
if [[ -z "$SUBJECT" ]]; then read -rp "Subject aus der Fehlermeldung: " SUBJECT; fi
SUBJECT=$(printf '%s' "$SUBJECT" | tr -d " '\"")
[[ "$SUBJECT" == repo:*:ref:refs/heads/* ]] || { echo "Das sieht nicht wie ein GitHub-Subject aus (repo:…:ref:refs/heads/…)."; exit 1; }

if [[ -z "${GRUPPE:-}" ]]; then read -rp "Gruppennummer (z. B. 07): " GRUPPE; fi
GRUPPE=$(printf '%02d' "$((10#$(printf '%s' "$GRUPPE" | tr -cd '0-9')))")
SP_NAME="gh-deploy-rg-infte-g${GRUPPE}"

CLIENT_ID=$(az ad app list --display-name "$SP_NAME" --query "[0].appId" -o tsv)
[[ -n "$CLIENT_ID" ]] || { echo "App-Registrierung $SP_NAME nicht gefunden – zuerst setup.sh ausführen."; exit 1; }

if [[ -n "$(az ad app federated-credential list --id "$CLIENT_ID" --query "[?subject=='$SUBJECT'].name" -o tsv)" ]]; then
  echo "• Dieses Subject ist schon eingetragen. Secrets in GitHub prüfen (AZURE_CLIENT_ID, AZURE_TENANT_ID)."
  exit 0
fi
NAME="g${GRUPPE}-fix-$(date +%H%M%S)"
az ad app federated-credential create --id "$CLIENT_ID" -o none --parameters "{
  \"name\": \"$NAME\",
  \"issuer\": \"https://token.actions.githubusercontent.com\",
  \"subject\": \"$SUBJECT\",
  \"audiences\": [\"api://AzureADTokenExchange\"]
}"
echo "✓ Verbundanmeldeinformation ergänzt: $SUBJECT"
echo "  Jetzt in GitHub: Actions → fehlgeschlagener Lauf → «Re-run all jobs»."
