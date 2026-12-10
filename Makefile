# Atajos del proyecto. Lo de Google Cloud lee la configuración de gcp.env (copia gcp.env.example).
-include gcp.env

REGION          ?= us-central1
IMAGE_TAG       ?=
BUILD_IMAGES    ?= true
DB_TIER         ?= db-f1-micro
DB_INSTANCE_NAME_OVERRIDE ?=
DB_SSL_MODE     ?= ENCRYPTED_ONLY
STARTUP_PROBE_TYPE ?= http
# Vacío en gcp.env cuenta como no definido
ifeq ($(strip $(TF_STATE_BUCKET)),)
TF_STATE_BUCKET = $(PROJECT_ID)-tfstate
endif
TERRAFORM       ?= terraform
PYTHON          ?= python3
TF               = $(TERRAFORM) -chdir=terraform
TF_VARS          = -var="project_id=$(PROJECT_ID)" -var="region=$(REGION)" -var="image_tag=$(IMAGE_TAG)" -var="build_invoker_member=$(BUILD_INVOKER_MEMBER)" -var="build_images=$(BUILD_IMAGES)" -var="db_tier=$(DB_TIER)" -var="db_instance_name_override=$(DB_INSTANCE_NAME_OVERRIDE)" -var="db_ssl_mode=$(DB_SSL_MODE)" -var="startup_probe_type=$(STARTUP_PROBE_TYPE)"

export PROJECT_ID REGION BILLING_ACCOUNT TF_STATE_BUCKET TERRAFORM

.PHONY: help check lint test audit smoke bootstrap init plan deploy entrega destroy grade _proyecto

help:
	@echo "En local (no necesitan Google Cloud):"
	@echo "  make check      estilo, pruebas y vulnerabilidades (lo mismo que el pipeline)"
	@echo "  make smoke      construye las imágenes y prueba la app con PostgreSQL (docker o podman)"
	@echo ""
	@echo "En Google Cloud (antes: cp gcp.env.example gcp.env y complétalo):"
	@echo "  make bootstrap  crea el proyecto, vincula la facturación y crea el bucket del state"
	@echo "  make deploy     terraform init + apply y completa ENTREGA.yaml"
	@echo "  make plan       muestra lo que cambiaría sin aplicarlo"
	@echo "  make destroy    destruye la infraestructura (el bucket del state se queda)"
	@echo "  make grade REPO=usuario/repositorio   corre el autocalificador"

# ---------------------------------------------------------------- local

check: lint test audit

lint:
	ruff check app/

# Cada servicio por separado: los dos se llaman main.py y chocan en un mismo proceso de pytest
test:
	pytest app/backend/tests
	pytest app/frontend/tests

audit:
	pip-audit -r app/backend/requirements.txt
	pip-audit -r app/frontend/requirements.txt

smoke:
	./scripts/smoke-test.sh

# ---------------------------------------------------------------- Google Cloud

_proyecto:
	@test -n "$(PROJECT_ID)" || { echo "Falta PROJECT_ID: cp gcp.env.example gcp.env y complétalo"; exit 1; }

bootstrap: _proyecto
	./scripts/bootstrap-gcp.sh

init: _proyecto
	$(TF) init -input=false -reconfigure -backend-config="bucket=$(TF_STATE_BUCKET)"

plan: init
	$(TF) plan -input=false $(TF_VARS)

deploy: init
	$(TF) apply -input=false $(TF_VARS)
	./scripts/write-entrega.sh

entrega:
	./scripts/write-entrega.sh

destroy: init
	$(TF) destroy -input=false $(TF_VARS)

grade:
	@test -n "$(REPO)" || { echo "Uso: make grade REPO=usuario/repositorio"; exit 1; }
	$(PYTHON) autocalificador/grade.py --repo $(REPO)
