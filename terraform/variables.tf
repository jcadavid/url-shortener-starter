variable "project_id" {
  description = "ID del proyecto de Google Cloud."
  type        = string
}

variable "region" {
  description = "Región donde se despliega todo."
  type        = string
  default     = "us-central1"
}

variable "db_tier" {
  description = "Tamaño de la instancia de Cloud SQL. db-f1-micro es el más pequeño (y barato)."
  type        = string
  default     = "db-f1-micro"
}

variable "max_instances" {
  description = "Máximo de instancias de cada servicio de Cloud Run."
  type        = number
  default     = 2
}

variable "image_tag" {
  description = "Etiqueta de las imágenes ya publicadas en Artifact Registry."
  type        = string
  default     = "40c8c57"
}
