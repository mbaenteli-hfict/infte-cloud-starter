#!/usr/bin/env bash
# FALLBACK – neuestes Image aus der Registry als neue Revision ausrollen.
# In der Azure Cloud Shell ausführen:  GRUPPE=07 bash fallback/deploy-cloudshell.sh
set -euo pipefail
if [[ -z "${GRUPPE:-}" ]]; then read -rp "Gruppennummer (z. B. 07): " GRUPPE; fi
GRUPPE=$(printf '%02d' "$((10#$(printf '%s' "$GRUPPE" | tr -cd '0-9')))")
RG="rg-infte-g${GRUPPE}"
APP_NAME="ca-infte-g${GRUPPE}"
ACR_NAME=$(az acr list -g "$RG" --query "[0].name" -o tsv)
[[ -n "$ACR_NAME" ]] || { echo "Keine Registry in $RG gefunden – zuerst setup.sh ausführen."; exit 1; }

TAG=$(az acr repository show-tags -n "$ACR_NAME" --repository app --orderby time_desc --top 1 -o tsv 2>/dev/null || true)
[[ -n "$TAG" ]] || { echo "Noch kein Image in $ACR_NAME/app – ist die Pipeline grün?"; exit 1; }
IMG="${ACR_NAME}.azurecr.io/app:${TAG}"
echo "Rolle aus: $IMG"

az config set extension.use_dynamic_install=yes_without_prompt -o none 2>/dev/null || true
ACR_USER=$(az acr credential show -n "$ACR_NAME" --query username -o tsv)
ACR_PASS=$(az acr credential show -n "$ACR_NAME" --query "passwords[0].value" -o tsv)
az containerapp registry set -n "$APP_NAME" -g "$RG" --server "${ACR_NAME}.azurecr.io" \
  --username "$ACR_USER" --password "$ACR_PASS" -o none
az containerapp ingress update -n "$APP_NAME" -g "$RG" --target-port 8080 -o none
az containerapp update -n "$APP_NAME" -g "$RG" --image "$IMG" --set-env-vars APP_VERSION="$TAG" -o none

URL=$(az containerapp show -n "$APP_NAME" -g "$RG" --query properties.configuration.ingress.fqdn -o tsv)
echo "✓ Neue Revision live: https://$URL (Version $TAG)"
