#!/bin/bash
# Activa HTTPS con un certificado gratuito de Let's Encrypt en la maquina de Azure ya creada.
# Se ejecuta en Azure Cloud Shell (Bash):
#
#   curl -fsSL https://raw.githubusercontent.com/ariancerna/LegalDeadline-Flow/main/deploy/azure/activar-https.sh | bash
#
# 1. Da a la IP publica un nombre gratuito: <etiqueta>.<region>.cloudapp.azure.com (si no lo tiene).
# 2. Abre el puerto 443 en el grupo de seguridad de la maquina.
# 3. Levanta Caddy delante del frontend: obtiene el certificado y redirige http -> https.
# Para otro nombre: ... | ETIQUETA=legaldeadline-utp bash
set -euo pipefail

GRUPO="rg-legaldeadline-flow"
VM="legaldeadline-flow"
ETIQUETA="${ETIQUETA:-legaldeadline-flow}"

paso() { printf '\n==> %s\n' "$*"; }

paso "Nombre para la IP publica"
PIP_ID=$(az network public-ip list -g "$GRUPO" --query "[0].id" -o tsv)
FQDN=$(az network public-ip show --ids "$PIP_ID" --query dnsSettings.fqdn -o tsv)
if [ -z "$FQDN" ]; then
  az network public-ip update --ids "$PIP_ID" --dns-name "$ETIQUETA" -o none
  FQDN=$(az network public-ip show --ids "$PIP_ID" --query dnsSettings.fqdn -o tsv)
fi
echo "$FQDN"

paso "Abriendo el puerto 443"
az network nsg rule show -g "$GRUPO" --nsg-name "$VM-nsg" -n permitir-https >/dev/null 2>&1 \
  || az network nsg rule create -g "$GRUPO" --nsg-name "$VM-nsg" -n permitir-https --priority 910 \
       --access Allow --protocol Tcp --direction Inbound --destination-port-ranges 443 -o none

paso "Activando HTTPS en la maquina (1-2 minutos)"
az vm run-command invoke -g "$GRUPO" -n "$VM" --command-id RunShellScript \
  --scripts "cd /opt/legaldeadline && git fetch --depth 1 origin main && git reset --hard origin/main && bash deploy/azure/https-en-vm.sh $FQDN" \
  --query "value[0].message" -o tsv | tail -n 8

paso "Esperando el certificado"
for ((i = 0; i < 20; i++)); do
  CODIGO=$(curl -s -o /dev/null --max-time 8 -w '%{http_code}' "https://$FQDN/api/v1/auth/me" || true)
  if [ "$CODIGO" = "401" ]; then
    printf '\nListo. Abre https://%s\n' "$FQDN"
    printf 'La direccion http:// y la IP redirigen a https.\n'
    exit 0
  fi
  printf '  %2d: esperando...\n' "$i"
  sleep 15
done
printf '\nEl certificado todavia no responde. Revisa los mensajes de Caddy con:\n'
printf '  az vm run-command invoke -g %s -n %s --command-id RunShellScript --scripts "docker logs --tail 30 legaldeadline-flow-caddy-1" --query "value[0].message" -o tsv\n' "$GRUPO" "$VM"
exit 1
