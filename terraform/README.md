# terraform/

Aquí va **todo** el Terraform de tu proyecto: la infraestructura que decidas montar para desplegar el
frontend, el backend y lo que necesiten.

Si un recurso no está en esta carpeta, no cuenta. Los únicos pasos manuales permitidos están listados en la
sección 4 del `README.md` principal.

## Arquitectura

```mermaid
flowchart LR
    user(["Persona"])
    subgraph gcp["Proyecto de Google Cloud"]
        web["Cloud Run<br/>shortener-frontend"]
        api["Cloud Run<br/>shortener-backend"]
        db[("Cloud SQL<br/>PostgreSQL 15")]
        sm["Secret Manager<br/>db-password · shared-secret"]
        ar["Artifact Registry<br/>imágenes"]
        cb["Cloud Build"]
    end
    user -->|HTTPS| web
    web -->|"HTTPS + X-Shared-Secret"| api
    api -->|"conector Cloud SQL<br/>/cloudsql/..."| db
    sm -.->|secretKeyRef| web
    sm -.->|secretKeyRef| api
    cb -->|push| ar
    ar -.->|imagen| web
    ar -.->|imagen| api
```

| Pieza | Servicio | Por qué |
|---|---|---|
| Frontend y backend | Cloud Run | Contenedores sin servidores que administrar; escala a cero y cobra por uso |
| Base de datos | Cloud SQL PostgreSQL 15, `db-f1-micro` | PostgreSQL gestionado, el tamaño más pequeño |
| Secretos | Secret Manager | `DB_PASSWORD` y `SHARED_SECRET` llegan a Cloud Run como `secretKeyRef`, nunca en claro |
| Imágenes | Cloud Build + Artifact Registry | Se construyen en la nube: no hace falta Docker local y salen en amd64 |

Seguridad:

- Cada servicio tiene su propia cuenta de servicio y solo puede leer los secretos que usa: el backend lee
  los dos, el frontend solo `shared-secret`.
- Cloud SQL no tiene redes autorizadas: solo se entra por el conector de Cloud SQL, con IAM
  (`roles/cloudsql.client`) y TLS obligatorio.
- El backend es alcanzable desde internet, pero toda ruta salvo `/health` exige `X-Shared-Secret` (`401`
  sin él). Los servicios usan `invoker_iam_disabled`, no `allUsers`.
- Las contraseñas las genera Terraform (`random_password`) y quedan en el *state*: por eso el bucket del
  *state* es privado, con acceso uniforme y prevención de acceso público.
- El evaluador tiene exactamente `roles/viewer` y `roles/resourcemanager.projectDeleter`
  (`iam_evaluador.tf`).

| Archivo | Contenido |
|---|---|
| `versions.tf` | Versiones, provider y backend `gcs` del *state* |
| `variables.tf` | `project_id`, `region`, tamaño de la base de datos, máximo de instancias |
| `apis.tf` | APIs que se habilitan (y una espera para que se propaguen) |
| `database.tf` | Instancia Cloud SQL, base de datos y usuario |
| `secrets.tf` | Secretos y sus valores |
| `iam.tf` | Cuentas de servicio y permisos |
| `images.tf`, `cloudbuild.yaml` | Artifact Registry y construcción de las imágenes con Cloud Build |
| `cloudrun.tf` | Servicios de Cloud Run |
| `iam_evaluador.tf` | Acceso del evaluador |
| `outputs.tf` | URL del frontend y del backend |

## Cómo desplegar

Necesitas `gcloud` y `terraform` (≥ 1.9). En macOS: `brew install hashicorp/tap/terraform` y
`brew install --cask google-cloud-sdk`. **Cloud Shell** (la terminal de la consola de Google Cloud) ya trae
los dos, además de `make` y `git`: basta con clonar el repositorio allí.

```bash
gcloud auth login
gcloud auth application-default login

cp gcp.env.example gcp.env   # completa PROJECT_ID; TF_STATE_BUCKET si el bucket ya existe con otro nombre
make bootstrap               # proyecto + facturación + bucket del state (los pasos manuales)
make deploy                  # terraform apply (~15 min la primera vez) y completa ENTREGA.yaml
```

Al terminar, `make deploy` muestra la URL del frontend y deja `ENTREGA.yaml` completo.

Si el proyecto y el bucket ya se crearon a mano, `make bootstrap` no los vuelve a crear: solo comprueba la
facturación, deja `gcloud` y las credenciales de Terraform apuntando al proyecto y activa el versionado del
bucket. Correrlo igual no hace daño.

Otros comandos: `make plan` (ver qué cambiaría), `make destroy` (borrar todo menos el bucket del
*state*), `make grade REPO=usuario/repositorio` (autocalificador).

Notas:

- Si el primer `apply` falla con `403` o `IAM_PERMISSION_DENIED`, es la propagación de un API o permiso
  recién habilitado: espera un minuto y repite `make deploy`.
- Cambiar el código de `app/` y repetir `make deploy` reconstruye solo la imagen que cambió y publica una
  revisión nueva.
- Para el costo, lo que cobra mientras existe es Cloud SQL: `make destroy` cuando no lo uses.
