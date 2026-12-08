#!/usr/bin/env bash
# Completa ENTREGA.yaml con los datos reales del despliegue (salidas de Terraform).
set -euo pipefail

TERRAFORM="${TERRAFORM:-terraform}"
cd "$(dirname "$0")/.."

project_id="$(${TERRAFORM} -chdir=terraform output -raw project_id)"
frontend_url="$(${TERRAFORM} -chdir=terraform output -raw frontend_url)"

cat > ENTREGA.yaml <<YAML
# Completa este archivo y déjalo en la raíz de tu repositorio.
# El autocalificador lo lee para encontrar tu despliegue.
# Lo genera scripts/write-entrega.sh (make entrega) a partir de las salidas de Terraform.

project_id: "${project_id}"      # ID del proyecto de Google Cloud donde lo desplegaste
frontend_url: "${frontend_url}"    # URL pública del frontend (la que abre una persona en el navegador)
YAML

echo "ENTREGA.yaml actualizado:"
grep -E '^(project_id|frontend_url):' ENTREGA.yaml
