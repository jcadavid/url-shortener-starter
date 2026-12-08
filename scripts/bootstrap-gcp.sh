#!/usr/bin/env bash
# Los dos únicos pasos manuales del README (sección 4), en un script:
#   1. crear el proyecto de Google Cloud y vincularle la facturación;
#   2. crear el bucket donde Terraform guarda su state.
# Se puede correr varias veces: lo que ya existe no se toca.
set -euo pipefail

: "${PROJECT_ID:?Falta PROJECT_ID (cópialo en gcp.env)}"
REGION="${REGION:-us-central1}"
TF_STATE_BUCKET="${TF_STATE_BUCKET:-${PROJECT_ID}-tfstate}"

echo "==> Proyecto ${PROJECT_ID}"
if gcloud projects describe "${PROJECT_ID}" >/dev/null 2>&1; then
  echo "    ya existe"
else
  gcloud projects create "${PROJECT_ID}"
fi

if [ -n "${BILLING_ACCOUNT:-}" ]; then
  echo "==> Vinculando la facturación ${BILLING_ACCOUNT}"
  gcloud billing projects link "${PROJECT_ID}" --billing-account="${BILLING_ACCOUNT}"
fi
if [ "$(gcloud billing projects describe "${PROJECT_ID}" --format='value(billingEnabled)' 2>/dev/null)" != "True" ]; then
  echo "AVISO: el proyecto no tiene facturación. Pon BILLING_ACCOUNT en gcp.env (gcloud billing accounts list)" >&2
  echo "       o vincúlala desde la consola, y vuelve a correr este paso." >&2
  exit 1
fi

echo "==> Proyecto por defecto de gcloud y de las credenciales de Terraform"
gcloud config set project "${PROJECT_ID}"
gcloud auth application-default set-quota-project "${PROJECT_ID}"

echo "==> Bucket del state gs://${TF_STATE_BUCKET}"
if gcloud storage buckets describe "gs://${TF_STATE_BUCKET}" --project="${PROJECT_ID}" >/dev/null 2>&1; then
  echo "    ya existe"
else
  # Privado siempre: el state guarda valores sensibles
  gcloud storage buckets create "gs://${TF_STATE_BUCKET}" \
    --project="${PROJECT_ID}" \
    --location="${REGION}" \
    --uniform-bucket-level-access \
    --public-access-prevention
fi
# También si el bucket se creó a mano: privado, permisos solo por IAM y con historial de versiones
gcloud storage buckets update "gs://${TF_STATE_BUCKET}" \
  --versioning \
  --uniform-bucket-level-access \
  --public-access-prevention

echo "==> Comprobando que el bucket del state no es público"
if gcloud storage buckets get-iam-policy "gs://${TF_STATE_BUCKET}" --format=json | grep -qE 'allUsers|allAuthenticatedUsers'; then
  echo "ERROR: el bucket del state tiene acceso público (allUsers/allAuthenticatedUsers). Quítalo antes de seguir." >&2
  exit 1
fi
echo "    privado"

echo "==> Listo. Siguiente paso: make deploy"
