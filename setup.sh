#!/usr/bin/env bash
# =============================================================================
# setup.sh – Azure-Setup pro Gruppe (Event «Chat · Code · Container · Cloud»)
#
# Voraussetzung: Das Gruppen-Repo ist bereits aus dem Template erstellt (öffentlich).
#
# Ausführen in der Azure Cloud Shell (Bash) durch die Cloud-Pilotin / den Cloud-Piloten:
#   git clone https://github.com/<benutzer>/<repo>.git && cd <repo> && bash setup.sh
# oder ohne Rückfragen:
#   GRUPPE=07 LOCATION=swedencentral GITHUB_REPO=meinuser/dt-app-g07 bash setup.sh
#
# Legt an:
#   1  prüft Subscription und erlaubte Regionen (Policy der Student-Subscription)
#   2  registriert die Ressourcenanbieter
#   3  Ressourcengruppe        rg-infte-gXX
#   4  Container Registry      Basic, Admin-Zugang aktiv (für das Event vereinfacht)
#   5  Container-Apps-Umgebung + Container App (0.25 vCPU / 0.5 GiB, min. 0 Replikate)
#   6  Deploy-Identität        App-Registrierung + Verbundanmeldeinformationen für GitHub
#                              (neues ID-Format seit 15.07.2026 und altes Namensformat)
#                              + Rolle «Mitwirkender» (Contributor) nur auf der Ressourcengruppe
# Am Schluss werden die Werte für GitHub ausgegeben und in setup-ausgabe.txt gespeichert.
# Das Skript ist wiederholbar: Bereits vorhandene Ressourcen werden wiederverwendet.
# =============================================================================
set -euo pipefail

say()  { printf '\n\033[1;34m== %s\033[0m\n' "$*"; }
ok()   { printf '   \033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '   \033[33m!\033[0m %s\n' "$*"; }
die()  { printf '\n\033[31mFEHLER:\033[0m %s\n' "$*" >&2; exit 1; }
interactive() { [[ -t 0 ]]; }

command -v az >/dev/null || die "Azure CLI nicht gefunden. Bitte in der Azure Cloud Shell (Bash) ausführen."
az account show >/dev/null 2>&1 || die "Nicht angemeldet. In der Cloud Shell ist man automatisch angemeldet – sonst: az login"

# ----------------------------------------------------------------------------- Eingaben
if [[ -z "${GRUPPE:-}" ]]; then read -rp "Gruppennummer (z. B. 07): " GRUPPE; fi
GRUPPE=$(printf '%s' "$GRUPPE" | tr -cd '0-9')
[[ -n "$GRUPPE" ]] || die "Gruppennummer fehlt."
GRUPPE=$(printf '%02d' "$((10#$GRUPPE))")

if [[ -z "${GITHUB_REPO:-}" ]]; then
  read -rp "GitHub-Repo der Gruppe (benutzer/repo oder die URL aus dem Browser): " GITHUB_REPO
fi
# URL, Leerzeichen, «.git» und Schrägstrich am Ende tolerieren
GITHUB_REPO=$(printf '%s' "$GITHUB_REPO" | tr -d ' ' | sed -E 's#^https?://(www\.)?github\.com/##; s#\.git$##; s#/+$##')
[[ "$GITHUB_REPO" =~ ^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$ ]] || die "GitHub-Repo bitte im Format benutzer/repo angeben."

SUB_ID=$(az account show --query id -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)
SUB_NAME=$(az account show --query name -o tsv)

RG="rg-infte-g${GRUPPE}"
ACA_ENV="cae-infte-g${GRUPPE}"
APP_NAME="ca-infte-g${GRUPPE}"
SP_NAME="gh-deploy-${RG}"
ACR_NAME="${ACR_NAME:-acrinfteg${GRUPPE}$(printf '%04d' $((RANDOM % 10000)))}"

# ----------------------------------------------------------------------------- 0 GitHub-Repo prüfen
say "0  GitHub-Repo $GITHUB_REPO prüfen"
# Seit 15.07.2026 enthält das OIDC-Subject neuer Repos die festen IDs von Besitzer und Repo:
#   repo:BESITZER@BESITZER-ID/REPO@REPO-ID:ref:refs/heads/main
GH_FULL="" ; GH_REPO_ID="${GH_REPO_ID:-}" ; GH_OWNER_ID="${GH_OWNER_ID:-}"
API_JSON=$(curl -fsS --max-time 15 -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/${GITHUB_REPO}" 2>/dev/null || true)
if [[ -n "$API_JSON" ]]; then
  read -r GH_FULL GH_REPO_ID GH_OWNER_ID < <(printf '%s' "$API_JSON" | python3 -c \
    'import json,sys; d=json.load(sys.stdin); print(d["full_name"], d["id"], d["owner"]["id"])')
  ok "gefunden: $GH_FULL (Repo-ID $GH_REPO_ID, Besitzer-ID $GH_OWNER_ID)"
else
  warn "Repo über die GitHub-API nicht gefunden. Mögliche Gründe:"
  warn "  – Repo noch nicht aus dem Template erstellt, privat oder Name vertippt"
  warn "  – GitHub-API-Limit der Cloud Shell erreicht"
  if [[ -z "$GH_REPO_ID" || -z "$GH_OWNER_ID" ]]; then
    interactive || die "GH_REPO_ID und GH_OWNER_ID setzen oder Skript interaktiv starten."
    warn "Öffnet im Browser:  https://api.github.com/repos/${GITHUB_REPO}"
    warn "Dort steht ganz oben \"id\" (Repo-ID) und unter \"owner\" nochmals \"id\" (Besitzer-ID)."
    read -rp "Repo-ID (ganz oben, nur Ziffern): " GH_REPO_ID
    read -rp "Besitzer-ID (unter owner, nur Ziffern): " GH_OWNER_ID
  fi
  GH_FULL="$GITHUB_REPO"
fi
[[ "$GH_REPO_ID" =~ ^[0-9]+$ && "$GH_OWNER_ID" =~ ^[0-9]+$ ]] || die "Repo-ID und Besitzer-ID müssen Zahlen sein."
GH_OWNER="${GH_FULL%%/*}" ; GH_NAME="${GH_FULL#*/}"
SUBJECT_ID="repo:${GH_OWNER}@${GH_OWNER_ID}/${GH_NAME}@${GH_REPO_ID}:ref:refs/heads/main"
SUBJECT_NAME="repo:${GH_FULL}:ref:refs/heads/main"

# ----------------------------------------------------------------------------- 1 Subscription und Regionen
say "1  Subscription und erlaubte Regionen"
N_SUBS=$(az account list --query "length([?state=='Enabled'])" -o tsv 2>/dev/null || echo 1)
ok "Aktive Subscription: $SUB_NAME"
if [[ "${N_SUBS:-1}" -gt 1 ]] && interactive; then
  warn "Ihr habt $N_SUBS aktive Subscriptions:"
  az account list --query "[?state=='Enabled'].name" -o tsv | sed 's/^/       /'
  read -rp "   Ist «$SUB_NAME» eure Azure-for-Students-Subscription? (j/n): " SUB_OK
  [[ "$SUB_OK" =~ ^[jJyY] ]] || die "Richtige Subscription wählen: az account set --subscription \"<Name>\" – dann Skript neu starten."
fi

region_params() {
  python3 -c '
import json, re, sys
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(0)
regions = set()
for a in data or []:
    for key, val in (a.get("parameters") or {}).items():
        v = (val or {}).get("value")
        if re.search("locat|region", key, re.I) and isinstance(v, list):
            regions.update(str(x).lower() for x in v)
print(" ".join(sorted(regions)))'
}
ALLOWED=$(az policy assignment list -o json 2>/dev/null | region_params || true)
if [[ -z "${ALLOWED// /}" ]]; then
  ALLOWED=$(az policy assignment list --disable-scope-strict-match -o json 2>/dev/null | region_params || true)
fi
if [[ -n "${ALLOWED// /}" ]]; then
  ok "Erlaubt laut Policy: $ALLOWED"
else
  warn "Keine Regionen-Policy gefunden – im Portal unter Policy → Zuweisungen prüfen."
fi
if [[ -z "${LOCATION:-}" ]]; then
  read -rp "Region (exakter Azure-Name, z. B. swedencentral): " LOCATION
fi
LOCATION=$(printf '%s' "$LOCATION" | tr '[:upper:]' '[:lower:]' | tr -d ' ')
if [[ -n "${ALLOWED// /}" && " $ALLOWED " != *" $LOCATION "* ]]; then
  die "Region '$LOCATION' ist nicht erlaubt. Erlaubt: $ALLOWED"
fi
ok "Region: $LOCATION"

# ----------------------------------------------------------------------------- 2 Anbieter
say "2  Ressourcenanbieter registrieren (kann 1–5 Minuten dauern)"
for ns in Microsoft.App Microsoft.ContainerRegistry Microsoft.OperationalInsights; do
  az provider register --namespace "$ns" --wait -o none
  ok "$ns"
done

# ----------------------------------------------------------------------------- 3 Ressourcengruppe
say "3  Ressourcengruppe $RG"
if az group show -n "$RG" -o none 2>/dev/null; then
  ok "$RG vorhanden (wird wiederverwendet)"
else
  az group create -n "$RG" -l "$LOCATION" --tags event=dt-chat-code-container-cloud gruppe="$GRUPPE" -o none
  ok "$RG angelegt"
fi
RG_ID=$(az group show -n "$RG" --query id -o tsv)

# ----------------------------------------------------------------------------- 4 Registry
say "4  Container Registry (Basic, Admin-Zugang aktiv)"
EXISTING_ACR=$(az acr list -g "$RG" --query "[0].name" -o tsv)
if [[ -n "$EXISTING_ACR" ]]; then
  ACR_NAME="$EXISTING_ACR"
  az acr update -n "$ACR_NAME" --admin-enabled true -o none
  ok "vorhanden: $ACR_NAME"
else
  az acr create -n "$ACR_NAME" -g "$RG" -l "$LOCATION" --sku Basic --admin-enabled true -o none
  ok "$ACR_NAME angelegt"
fi

# ----------------------------------------------------------------------------- 5 Container Apps
say "5  Container-Apps-Umgebung und Container App"
az config set extension.use_dynamic_install=yes_without_prompt -o none 2>/dev/null || true
if ! az containerapp env show -n "$ACA_ENV" -g "$RG" -o none 2>/dev/null; then
  # Azure for Students erlaubt nur EINE Container-Apps-Umgebung pro Subscription.
  OTHER_ENV=$(az containerapp env list --query "[].[name, resourceGroup]" -o tsv 2>/dev/null \
              | awk -v rg="$RG" 'tolower($2) != tolower(rg) {print $1 " (Ressourcengruppe " $2 ")"}' || true)
  if [[ -n "$OTHER_ENV" ]]; then
    die "In dieser Subscription gibt es schon eine Container-Apps-Umgebung: $OTHER_ENV
       Azure for Students erlaubt nur eine. Diese löschen oder die Subscription eines anderen Gruppenmitglieds verwenden."
  fi
  az containerapp env create -n "$ACA_ENV" -g "$RG" -l "$LOCATION" -o none
fi
ok "Umgebung $ACA_ENV"
if ! az containerapp show -n "$APP_NAME" -g "$RG" -o none 2>/dev/null; then
  # Platzhalter-App in kleinster Grösse; die Pipeline ersetzt das Image später.
  az containerapp create -n "$APP_NAME" -g "$RG" --environment "$ACA_ENV" \
    --image mcr.microsoft.com/k8se/quickstart:latest \
    --target-port 80 --ingress external \
    --cpu 0.25 --memory 0.5Gi --min-replicas 0 --max-replicas 1 -o none
fi
ok "Container App $APP_NAME (0.25 vCPU / 0.5 GiB, min. 0 Replikate)"

# ----------------------------------------------------------------------------- 6 Deploy-Identität
say "6  Deploy-Identität für GitHub Actions (OIDC, ohne Passwort)"
CLIENT_ID=$(az ad app list --display-name "$SP_NAME" --query "[0].appId" -o tsv 2>/dev/null || true)
if [[ -z "$CLIENT_ID" ]]; then
  if ! CLIENT_ID=$(az ad app create --display-name "$SP_NAME" --query appId -o tsv 2>/dev/null); then
    warn "App-Registrierung ist in diesem Tenant nicht erlaubt."
    warn "→ Fallback-Weg nutzen: README.md, Abschnitt «Fallback ohne App-Registrierung»."
    warn "  Die Ressourcen 1–5 sind angelegt; die ACR-Zugangsdaten zeigt:"
    warn "  az acr credential show -n $ACR_NAME"
    exit 2
  fi
fi
ok "App-Registrierung $SP_NAME (Client-ID $CLIENT_ID)"

SP_OID=$(az ad sp show --id "$CLIENT_ID" --query id -o tsv 2>/dev/null || true)
if [[ -z "$SP_OID" ]]; then
  SP_OID=$(az ad sp create --id "$CLIENT_ID" --query id -o tsv)
fi
ok "Service Principal"

add_fic() {  # $1 = Name, $2 = Subject
  if [[ -z "$(az ad app federated-credential list --id "$CLIENT_ID" --query "[?subject=='$2'].name" -o tsv)" ]]; then
    az ad app federated-credential create --id "$CLIENT_ID" -o none --parameters "{
      \"name\": \"$1\",
      \"issuer\": \"https://token.actions.githubusercontent.com\",
      \"subject\": \"$2\",
      \"audiences\": [\"api://AzureADTokenExchange\"]
    }"
  fi
  ok "Verbundanmeldeinformation $2"
}
add_fic "g${GRUPPE}-id-${GH_REPO_ID}" "$SUBJECT_ID"                                  # neue Repos (ab 15.07.2026)
add_fic "g${GRUPPE}-name-$(printf '%s' "$GH_FULL" | tr -c 'A-Za-z0-9-' '-')" "$SUBJECT_NAME"  # ältere Repos

# Rollenzuweisung: der neue Service Principal braucht manchmal einige Sekunden.
for i in 1 2 3 4 5 6; do
  if az role assignment create --assignee-object-id "$SP_OID" --assignee-principal-type ServicePrincipal \
       --role Contributor --scope "$RG_ID" -o none 2>/dev/null; then
    ok "Rolle «Mitwirkender» (Contributor) auf $RG"
    break
  fi
  [[ $i -eq 6 ]] && die "Rollenzuweisung fehlgeschlagen. Skript in 1 Minute erneut starten."
  sleep 10
done

# ----------------------------------------------------------------------------- Ausgabe
OUT=$(cat <<EOF

=====================================================================
 Werte für GitHub → Settings → Secrets and variables → Actions
=====================================================================
 Repository: https://github.com/${GH_FULL}

 Tab «Secrets»  (New repository secret)
   AZURE_CLIENT_ID        ${CLIENT_ID}
   AZURE_TENANT_ID        ${TENANT_ID}
   AZURE_SUBSCRIPTION_ID  ${SUB_ID}

 Tab «Variables»  (New repository variable)
   ACR_NAME               ${ACR_NAME}
   APP_NAME               ${APP_NAME}
   RESOURCE_GROUP         ${RG}
   ACA_ENV                ${ACA_ENV}
=====================================================================
 Jetzt sofort in euer Arbeitsdokument im Gruppenordner (Google Drive)
 kopieren: Eine Cloud Shell ohne Speicherkonto löscht setup-ausgabe.txt
 beim Schliessen. Die Werte sind keine Passwörter – nicht ins Repo stellen.
 Werte verloren? Skript einfach nochmals starten – es legt nichts doppelt an.
EOF
)
printf '%s\n' "$OUT"
printf '%s\n' "$OUT" > setup-ausgabe.txt
ok "Gespeichert in $(pwd)/setup-ausgabe.txt"
