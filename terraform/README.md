# terraform/

Aquí se define la infraestructura de Google Cloud para desplegar el acortador.
La única infraestructura que debe existir antes de Terraform es el proyecto
de Google Cloud y el bucket remoto donde se guarda el estado.

## Arquitectura

```mermaid
flowchart LR
    user(["Persona"])
    subgraph gcp["Proyecto de Google Cloud"]
        web["Cloud Run<br/>frontend"]
        api["Cloud Run<br/>backend"]
        db[("Cloud SQL<br/>PostgreSQL 15")]
        sm["Secret Manager<br/>db-password · shared-secret"]
        ar["Artifact Registry<br/>acortador"]
        cb["Cloud Build<br/>sa-build"]
        bucket["Cloud Storage<br/>build sources"]
    end
    user -->|HTTPS| web
    web -->|"HTTPS + X-Shared-Secret"| api
    api -->|"Cloud SQL connector"| db
    sm -.->|secretKeyRef| web
    sm -.->|secretKeyRef| api
    cb -->|push| ar
    bucket -->|source| cb
    ar -.->|imagen| web
    ar -.->|imagen| api
```

| Pieza | Servicio | Descripción |
|---|---|---|
| Frontend y backend | Cloud Run | Servicios `frontend` y `backend`, escala a cero. |
| Base de datos | Cloud SQL PostgreSQL 15 | Instancia PostgreSQL administrada. |
| Secretos | Secret Manager | `DB_PASSWORD` y `SHARED_SECRET` como referencias a versiones. |
| Imágenes | Cloud Build + Artifact Registry | Construcción de imágenes Docker y publicación en el repositorio `acortador`. |
| Fuentes de construcción | Cloud Storage | Bucket temporal privado con regla de limpieza a siete días. |

## Seguridad

- El backend y el frontend tienen cuentas de servicio distintas.
- El backend puede leer `db-password` y `shared-secret`; el frontend solo puede leer `shared-secret`.
- Cloud Run mantiene la comprobación IAM (`invoker_iam_disabled = false`) y concede
  `roles/run.invoker` a `allUsers` en ambos servicios. Por ello, ambos servicios son
  invocables públicamente. Las operaciones protegidas del backend requieren
  `X-Shared-Secret`; `/health` es público.
- Cloud SQL se conecta desde Cloud Run mediante el conector de Cloud SQL. El modo TLS
  predeterminado es `ENCRYPTED_ONLY`; los conectores de Cloud SQL cifran automáticamente
  las conexiones.
- `random_password.db_password` genera la contraseña de PostgreSQL y el mismo valor
  alimenta al usuario SQL y a la versión de `db-password`.
- La contraseña de base de datos se conserva en el estado de Terraform. El bucket del
  estado debe ser privado, con acceso uniforme y prevención de acceso público.
- `shared_secret` se genera como valor efímero y se escribe en Secret Manager mediante
  un atributo de escritura únicamente.
- Cloud Build utiliza `sa-build`, con permisos para escribir logs, leer las fuentes y
  publicar imágenes en Artifact Registry. La identidad que ejecuta Terraform recibe
  permiso para enviar builds y actuar como esa cuenta.
- El evaluador recibe `roles/viewer` y `roles/resourcemanager.projectDeleter`
  mediante `iam_evaluador.tf`; este último permiso debe revisarse con el responsable
  de evaluación.

## Construcción de imágenes

Por defecto, `BUILD_IMAGES=true` y Terraform construye las imágenes de `app/backend`
y `app/frontend` mediante `gcloud builds submit`.

Si `IMAGE_TAG` está vacío, la etiqueta se deriva del hash de los archivos de cada
servicio. Por tanto, un cambio en el código o en el Dockerfile produce una etiqueta
nueva, reconstruye la imagen correspondiente y cambia la referencia de Cloud Run.

Se puede indicar una etiqueta explícita en `IMAGE_TAG`. Para conservar imágenes ya
publicadas sin reconstruirlas, se puede usar `BUILD_IMAGES=false`; esto se reserva
para reconciliar una infraestructura existente, no para un despliegue limpio.

## Base de datos y probes

- En una instalación nueva, el nombre de Cloud SQL se genera como
  `acortador-pg-<sufijo aleatorio>`. Esto evita reutilizar el mismo identificador
  en reconstrucciones distintas.
- `DB_INSTANCE_NAME_OVERRIDE` permite adoptar una instancia existente. Déjalo vacío
  en un proyecto nuevo.
- `DB_TIER` controla el tamaño de la instancia.
- `DB_SSL_MODE` usa `ENCRYPTED_ONLY` por defecto.
- Los servicios nuevos usan una startup probe HTTP sobre `/health`. Los dos
  servicios implementan ese endpoint.
- `STARTUP_PROBE_TYPE=tcp` está disponible para conservar la configuración TCP
  de una instalación ya existente.

## Archivos

| Archivo | Contenido |
|---|---|
| `versions.tf` | Versiones, provider y backend GCS del estado |
| `variables.tf` | Proyecto, región, tier SQL, configuración de build y probes |
| `apis.tf` | APIs requeridas |
| `database.tf` | Instancia Cloud SQL, base de datos y usuario |
| `secrets.tf` | Secretos y versiones |
| `iam.tf` | Cuentas de servicio y permisos |
| `images.tf`, `cloudbuild.yaml` | Artifact Registry, bucket y construcción Docker |
| `cloudrun.tf` | Servicios Cloud Run y acceso IAM |
| `iam_evaluador.tf` | Permisos del evaluador |
| `outputs.tf` | URLs de los servicios |

## Despliegue

Requisitos: `gcloud`, Terraform 1.10 o superior, `make` y `git`.
Terraform 1.10 es necesario por el uso de recursos efímeros.

```bash
gcloud auth login
gcloud auth application-default login

cp gcp.env.example gcp.env
```

Cambia `BUILD_INVOKER_MEMBER` por tu correo. Los demás valores de `gcp.env.example` son los del
despliegue actual: conservarlos evita que Terraform reemplace la base de datos.
El bucket remoto de estado debe existir antes de `terraform init`; `make bootstrap`
puede crear el proyecto, vincular facturación y crear ese bucket.

```bash
make bootstrap
make plan
make deploy
```

Para desplegar en un proyecto nuevo, deja vacíos `IMAGE_TAG` y
`DB_INSTANCE_NAME_OVERRIDE`, y conserva `BUILD_IMAGES=true`,
`DB_SSL_MODE=ENCRYPTED_ONLY` y `STARTUP_PROBE_TYPE=http`.

`make deploy` ejecuta Terraform y completa `ENTREGA.yaml`.

## Destruir y reconstruir

```bash
make destroy
make deploy
```

`make destroy` elimina la infraestructura administrada por Terraform, incluidos
Cloud SQL, los secretos, Cloud Run, Artifact Registry y el bucket temporal de
construcción. El bucket remoto de estado queda fuera de Terraform y se conserva.

La base de datos y sus datos se pierden al destruir Cloud SQL. El siguiente
`make deploy` genera una nueva instancia, nuevas contraseñas y nuevas versiones
de secretos, y construye las imágenes de nuevo.

**No ejecutes `make destroy` en un proyecto con datos que necesites conservar.**
Para comprobar el ciclo completo, usa un proyecto de prueba independiente.

Otros comandos:

```bash
make plan
make destroy
make grade REPO=usuario/repositorio
```
