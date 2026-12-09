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
  description = "Etiqueta opcional. Vacía significa usar el hash del código fuente."
  type        = string
  default     = ""
}


variable "build_invoker_member" {
  description = "Identidad que ejecuta Terraform y envía las construcciones a Cloud Build."
  type        = string

  validation {
    condition     = length(trimspace(var.build_invoker_member)) > 0
    error_message = "Debes indicar la identidad que ejecutará Cloud Build."
  }
}

variable "build_images" {
  description = "Construir las imágenes Docker. Debe ser true para un despliegue nuevo."
  type        = bool
  default     = true
}


variable "db_instance_name_override" {
  description = "Nombre de una instancia SQL existente. Vacío genera un nombre aleatorio."
  type        = string
  default     = ""
}


variable "db_ssl_mode" {
  description = "Modo TLS de Cloud SQL."
  type        = string
  default     = "ENCRYPTED_ONLY"

  validation {
    condition = contains(
      ["ENCRYPTED_ONLY", "ALLOW_UNENCRYPTED_AND_ENCRYPTED"],
      var.db_ssl_mode
    )
    error_message = "db_ssl_mode debe ser ENCRYPTED_ONLY o ALLOW_UNENCRYPTED_AND_ENCRYPTED."
  }
}


variable "startup_probe_type" {
  description = "Tipo de startup probe de Cloud Run."
  type        = string
  default     = "http"

  validation {
    condition     = contains(["http", "tcp"], var.startup_probe_type)
    error_message = "startup_probe_type debe ser http o tcp."
  }
}
