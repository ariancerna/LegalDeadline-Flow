#!/bin/bash
# Crea en Azure todo lo necesario para LegalDeadline Flow y espera a que la aplicación responda.
# Se ejecuta en Azure Cloud Shell (Bash), que ya tiene iniciada tu sesión:
#
#   curl -fsSL https://raw.githubusercontent.com/ariancerna/LegalDeadline-Flow/main/deploy/azure/crear-servidor.sh | bash
#
# Crea el grupo de recursos «rg-legaldeadline-flow» con:
#   - una máquina virtual Ubuntu Server 24.04 de las gratuitas de Azure for Students
#     (Standard_B2ats_v2; si no está disponible, Standard_B1s), que se instala sola con cloud-init.sh;
#   - una IP pública estática y el puerto 80 abierto. SSH no queda abierto a internet: el registro
#     de instalación se consulta con «az vm run-command» (ver docs/despliegue-azure.md).
# Si la región o el tamaño no están permitidos en la suscripción, prueba los siguientes.
# Si la máquina ya existe, no crea otra: muestra su dirección.
set -euo pipefail

GRUPO="rg-legaldeadline-flow"
VM="legaldeadline-flow"
REGIONES="${REGION:-eastus eastus2 westus2 westus3 centralus southcentralus northcentralus canadacentral brazilsouth westeurope northeurope uksouth}"
# Primero los gratuitos del primer año (1 GB); si no hay capacidad, otros de la serie B y, como último
# recurso, tamaños de propósito general de las series D, F y A. Los que no son gratuitos se pagan con el
# crédito de la cuenta (de unos 15 a 70 USD al mes según el tamaño).
TAMANOS="${TAMANO:-Standard_B2ats_v2 Standard_B1s Standard_B1ms Standard_B2s Standard_B2als_v2 Standard_D2as_v5 Standard_D2s_v5 Standard_D2s_v3 Standard_DS1_v2 Standard_F2s_v2 Standard_A2_v2}"
IMAGEN="Canonical:ubuntu-24_04-lts:server:latest"
CLOUD_INIT_URL="https://raw.githubusercontent.com/ariancerna/LegalDeadline-Flow/main/deploy/azure/cloud-init.sh"
ESPERA_MAX_MIN=45

paso() { printf '\n==> %s\n' "$*"; }

paso "Suscripción"
az account show --query "{nombre:name, id:id}" -o tsv

if az vm show -g "$GRUPO" -n "$VM" >/dev/null 2>&1; then
  echo "La máquina $VM ya existe; no se crea otra."
  az vm start -g "$GRUPO" -n "$VM" >/dev/null 2>&1 || true
else
  # Un grupo sin máquina es lo que quedó de un intento anterior: se borra y se espera a que desaparezca.
  if az group show -n "$GRUPO" >/dev/null 2>&1; then
    paso "Borrando lo que quedó de un intento anterior"
    az group delete -n "$GRUPO" --yes -o none 2>/dev/null || true
    az group wait --deleted -n "$GRUPO" 2>/dev/null || true
  fi
  curl -fsSL "$CLOUD_INIT_URL" -o /tmp/legaldeadline-cloud-init.sh
  # La CLI de Azure lee los datos personalizados como latin-1: se dejan solo caracteres ASCII.
  python3 -c "import sys; p=sys.argv[1]; d=open(p, encoding='utf-8').read(); open(p, 'w', encoding='ascii', errors='ignore').write(d)" /tmp/legaldeadline-cloud-init.sh || true
  CREADA=""
  for REGION_ACTUAL in $REGIONES; do
    # Solo los tamaños que Azure ofrece a esta suscripción en la región (evita intentos que fallan seguro).
    OFRECIDOS=$(az vm list-skus -l "$REGION_ACTUAL" --resource-type virtualMachines --query "[].name" -o tsv 2>/dev/null || true)
    for TAMANO_ACTUAL in $TAMANOS; do
      if [ -n "$OFRECIDOS" ] && ! grep -qx "$TAMANO_ACTUAL" <<<"$OFRECIDOS"; then
        echo "  $TAMANO_ACTUAL no se ofrece a esta suscripción en $REGION_ACTUAL; se omite."
        continue
      fi
      paso "Creando la máquina en $REGION_ACTUAL ($TAMANO_ACTUAL)"
      if ! az group show -n "$GRUPO" >/dev/null 2>&1; then
        az group create -n "$GRUPO" -l "$REGION_ACTUAL" -o none || { echo "No se pudo crear el grupo de recursos en $REGION_ACTUAL; se prueba otra región."; continue 2; }
      fi
      if az vm create -g "$GRUPO" -n "$VM" -l "$REGION_ACTUAL" \
          --image "$IMAGEN" --size "$TAMANO_ACTUAL" \
          --admin-username azureuser --generate-ssh-keys \
          --custom-data /tmp/legaldeadline-cloud-init.sh \
          --public-ip-sku Standard --nsg-rule NONE \
          --os-disk-size-gb 30 --storage-sku StandardSSD_LRS \
          -o none 2>/tmp/legaldeadline-error.txt; then
        CREADA="$REGION_ACTUAL $TAMANO_ACTUAL"
        break 2
      fi
      MOTIVO=$(grep -oE '\((SkuNotAvailable|QuotaExceeded|RequestDisallowedByPolicy|ResourceGroupBeingDeleted|InvalidResourceGroupLocation|[A-Za-z]+NotAvailable[A-Za-z]*)\)' /tmp/legaldeadline-error.txt | tail -1)
      echo "No se pudo con $TAMANO_ACTUAL en $REGION_ACTUAL ${MOTIVO:-(error de Azure)}; se prueba la siguiente opción."
      # Si Azure rechazó el tamaño en la validación previa no se creó nada y el grupo se reutiliza.
      # En otro caso se borra lo que haya quedado a medias (el grupo no tiene máquina).
      case "$MOTIVO" in
        *SkuNotAvailable*|*QuotaExceeded*) ;;
        *)
          az group delete -n "$GRUPO" --yes -o none 2>/dev/null || true
          az group wait --deleted -n "$GRUPO" 2>/dev/null || true
          ;;
      esac
    done
  done
  if [ -z "$CREADA" ]; then
    echo "No se pudo crear la máquina con ninguna región ni tamaño. Revisa la sección «Si algo falla» de docs/despliegue-azure.md."
    exit 1
  fi
  echo "Máquina creada: $CREADA"

fi

# Puerto 80: grupo de seguridad propio asociado a la tarjeta de red real de la máquina. «az vm open-port»
# busca la tarjeta por un nombre fijo y falla con versiones recientes de la CLI. Es idempotente.
paso "Abriendo el puerto 80"
NIC_ID=$(az vm show -g "$GRUPO" -n "$VM" --query "networkProfile.networkInterfaces[0].id" -o tsv)
UBICACION=$(az vm show -g "$GRUPO" -n "$VM" --query location -o tsv)
az network nsg show -g "$GRUPO" -n "$VM-nsg" >/dev/null 2>&1 \
  || az network nsg create -g "$GRUPO" -n "$VM-nsg" -l "$UBICACION" -o none
az network nsg rule show -g "$GRUPO" --nsg-name "$VM-nsg" -n permitir-http >/dev/null 2>&1 \
  || az network nsg rule create -g "$GRUPO" --nsg-name "$VM-nsg" -n permitir-http --priority 900 \
       --access Allow --protocol Tcp --direction Inbound --destination-port-ranges 80 -o none
az network nic update --ids "$NIC_ID" --network-security-group "$VM-nsg" -o none

IP=$(az vm show -d -g "$GRUPO" -n "$VM" --query publicIps -o tsv)
echo "IP: $IP"

paso "Esperando a que la aplicación responda en http://$IP (la primera vez tarda 20–30 minutos)"
# /api/v1/auth/me responde 401 (pide iniciar sesión) solo cuando nginx y el backend ya funcionan.
for ((min = 0; min <= ESPERA_MAX_MIN; min++)); do
  CODIGO=$(curl -s -o /dev/null --max-time 5 -w '%{http_code}' "http://$IP/api/v1/auth/me" || true)
  if [ "$CODIGO" = "401" ]; then break; fi
  printf '  %2d min: instalando...\n' "$min"
  sleep 60
done

CODIGO=$(curl -s -o /dev/null --max-time 5 -w '%{http_code}' "http://$IP/api/v1/auth/me" || true)
if [ "$CODIGO" = "401" ]; then
  printf '\nListo. Abre http://%s e inicia sesión con una cuenta demo.\n' "$IP"
else
  printf '\nLa instalación sigue en curso o falló. Para ver el avance, ejecuta en Cloud Shell:\n'
  printf '  az vm run-command invoke -g %s -n %s --command-id RunShellScript --scripts "tail -n 40 /var/log/legaldeadline-instalacion.log" --query "value[0].message" -o tsv\n' "$GRUPO" "$VM"
  printf 'La aplicación quedará en http://%s\n' "$IP"
fi
