#!/usr/bin/env bash
# Prueba de humo con contenedores: construye las dos imágenes, levanta PostgreSQL, backend y frontend,
# y comprueba el recorrido completo: crear un enlace, redirigir (302) y contar el clic.
# Funciona con Docker o con Podman (CONTAINER_CLI=podman). La usa también el pipeline.
set -euo pipefail

cd "$(dirname "$0")/.."

if [ -z "${CONTAINER_CLI:-}" ]; then
  if command -v docker >/dev/null 2>&1; then CONTAINER_CLI=docker
  elif command -v podman >/dev/null 2>&1; then CONTAINER_CLI=podman
  else echo "Hace falta docker o podman" >&2; exit 1
  fi
fi
cli="${CONTAINER_CLI}"
puerto="${SMOKE_PORT:-18080}"
red="shortener-smoke"

limpiar() {
  if [ "${1:-0}" != "0" ]; then
    for c in db backend frontend; do
      echo "----- logs de ${c}"
      "${cli}" logs "${red}-${c}" 2>&1 | tail -30 || true
    done
  fi
  "${cli}" rm -f "${red}-db" "${red}-backend" "${red}-frontend" >/dev/null 2>&1 || true
  "${cli}" network rm "${red}" >/dev/null 2>&1 || true
}
trap 'rc=$?; limpiar $rc; exit $rc' EXIT
limpiar 0

echo "==> Construyendo imágenes con ${cli}"
"${cli}" build -q -t shortener-backend:smoke app/backend
"${cli}" build -q -t shortener-frontend:smoke app/frontend

# Valores desechables generados en cada ejecución: nada queda en el repositorio
DB_PASSWORD="$(openssl rand -hex 16)"
SHARED_SECRET="$(openssl rand -hex 16)"
if [ -n "${GITHUB_ACTIONS:-}" ]; then
  echo "::add-mask::${DB_PASSWORD}"
  echo "::add-mask::${SHARED_SECRET}"
fi
export DB_PASSWORD SHARED_SECRET

echo "==> Levantando PostgreSQL, backend y frontend"
"${cli}" network create "${red}" >/dev/null
"${cli}" run -d --name "${red}-db" --network "${red}" \
  -e POSTGRES_USER=shortener -e POSTGRES_DB=shortener -e POSTGRES_PASSWORD="${DB_PASSWORD}" \
  docker.io/library/postgres:15 >/dev/null
# -h 127.0.0.1: el servidor temporal de inicialización no escucha por TCP
for _ in $(seq 1 90); do
  "${cli}" exec "${red}-db" pg_isready -q -h 127.0.0.1 -U shortener && break
  sleep 1
done

"${cli}" run -d --name "${red}-backend" --network "${red}" \
  -e DB_HOST="${red}-db" -e DB_PASSWORD -e SHARED_SECRET \
  shortener-backend:smoke >/dev/null
"${cli}" run -d --name "${red}-frontend" --network "${red}" -p "${puerto}:8080" \
  -e BACKEND_URL="http://${red}-backend:8080" -e SHARED_SECRET \
  shortener-frontend:smoke >/dev/null

base="http://localhost:${puerto}"
# El frontend responde 502 mientras el backend no está listo
for _ in $(seq 1 60); do
  curl -fsS "${base}/api/links" >/dev/null 2>&1 && break
  sleep 1
done

echo "==> Recorrido completo"
destino="https://example.com/smoke-$(date +%s)"
code="$(curl -fsS -X POST "${base}/api/links" -H 'content-type: application/json' \
  -d "{\"url\": \"${destino}\"}" | python3 -c 'import json,sys; print(json.load(sys.stdin)["code"])')"
echo "    enlace creado: ${code}"

redireccion="$(curl -sS -o /dev/null -w '%{http_code} %{redirect_url}' "${base}/${code}")"
echo "    redirección: ${redireccion}"
test "${redireccion}" = "302 ${destino}"

clics="$(curl -fsS "${base}/api/links/${code}/stats" | python3 -c 'import json,sys; print(json.load(sys.stdin)["clicks"])')"
echo "    clics: ${clics}"
test "${clics}" = "1"

sin_secreto="$("${cli}" exec "${red}-frontend" python -c "
import urllib.error, urllib.request
try:
    urllib.request.urlopen('http://${red}-backend:8080/links')
    print(200)
except urllib.error.HTTPError as e:
    print(e.code)")"
echo "    backend sin secreto: ${sin_secreto}"
test "${sin_secreto}" = "401"

echo "==> OK: la aplicación funciona de punta a punta"
