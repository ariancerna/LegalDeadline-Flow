#!/bin/bash
# Activa HTTPS dentro de la maquina. Lo ejecuta activar-https.sh con "az vm run-command":
#   bash /opt/legaldeadline/deploy/azure/https-en-vm.sh <dominio>
set -euo pipefail
DOMINIO="$1"
cd /opt/legaldeadline
git fetch --depth 1 origin main
git reset --hard origin/main
if grep -q '^DOMINIO=' .env; then
  sed -i "s|^DOMINIO=.*|DOMINIO=$DOMINIO|" .env
else
  echo "DOMINIO=$DOMINIO" >> .env
fi
docker compose -f compose.yaml -f deploy/azure/compose.azure.yaml -f deploy/azure/compose.https.yaml up -d
docker compose -f compose.yaml -f deploy/azure/compose.azure.yaml -f deploy/azure/compose.https.yaml ps
