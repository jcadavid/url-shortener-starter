terraform {
  required_version = ">= 1.9"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.14"
    }
  }

  # State remoto en Cloud Storage. El bucket se crea a mano (scripts/bootstrap-gcp.sh)
  # y se pasa al iniciar: terraform init -backend-config="bucket=<PROJECT_ID>-tfstate"
  backend "gcs" {
    prefix = "url-shortener/state"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
