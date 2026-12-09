###############################################################################
# Inférence locale GPU (Ollama, vLLM) — AISIA v6.14.50.
#
# Services optionnels, désactivés par défaut (image vide = service absent).
# Ils se placent sur les workers GPU étiquetés par les modules cloud
# (`aisia.ollama_cloud=yes`, `aisia.vllm=yes`, voir leur sortie
# `gpu_swarm_label_commands`), en mode global : une tâche par nœud GPU.
#
# Les GPU sont vus grâce au runtime NVIDIA par défaut posé par cloud-init
# (NVIDIA_VISIBLE_DEVICES=all). Les images ne sont PAS imposées : à épingler
# sur une version officielle vérifiée (tag flottant déconseillé).
###############################################################################

locals {
  ollama_cloud_enabled = var.ollama_cloud_image != ""
  vllm_cloud_enabled   = var.vllm_cloud_image != ""
}

resource "terraform_data" "vllm_cloud_guard" {
  count = local.vllm_cloud_enabled ? 1 : 0
  input = var.vllm_cloud_model

  lifecycle {
    precondition {
      condition     = var.vllm_cloud_model != ""
      error_message = "vllm_cloud_image est renseignée : vllm_cloud_model (modèle à servir) est obligatoire."
    }
  }
}

resource "docker_service" "ollama_cloud" {
  count = local.ollama_cloud_enabled ? 1 : 0
  name  = "${var.stack_name}_ollama-cloud"

  task_spec {
    container_spec {
      image = var.ollama_cloud_image
      env = {
        OLLAMA_HOST                = "0.0.0.0:11434"
        OLLAMA_MODELS              = var.gpu_model_store_path
        NVIDIA_VISIBLE_DEVICES     = "all"
        NVIDIA_DRIVER_CAPABILITIES = "compute,utility"
      }

      # Modèles sur le disque LOCAL du nœud, jamais NFS.
      mounts {
        target = var.gpu_model_store_path
        source = var.gpu_model_store_path
        type   = "bind"
      }
    }

    networks_advanced {
      name = docker_network.aisia.id
    }

    placement {
      constraints = var.placement_ollama_cloud
    }

    restart_policy {
      condition    = "any"
      delay        = "5s"
      max_attempts = 5
      window       = "120s"
    }
  }

  mode {
    global = true
  }

  labels {
    label = "com.docker.stack.namespace"
    value = var.stack_name
  }
  labels {
    label = "aisia.fr/component"
    value = "ollama-cloud"
  }
}

resource "docker_service" "vllm_cloud" {
  count = local.vllm_cloud_enabled ? 1 : 0
  name  = "${var.stack_name}_vllm-cloud"

  task_spec {
    container_spec {
      image = var.vllm_cloud_image
      args = [
        "--model", var.vllm_cloud_model,
        "--tensor-parallel-size", tostring(var.vllm_cloud_tensor_parallel),
        "--download-dir", var.gpu_model_store_path,
      ]
      env = {
        NVIDIA_VISIBLE_DEVICES     = "all"
        NVIDIA_DRIVER_CAPABILITIES = "compute,utility"
      }

      mounts {
        target = var.gpu_model_store_path
        source = var.gpu_model_store_path
        type   = "bind"
      }
    }

    networks_advanced {
      name = docker_network.aisia.id
    }

    placement {
      constraints = var.placement_vllm
    }

    restart_policy {
      condition    = "any"
      delay        = "10s"
      max_attempts = 5
      window       = "300s"
    }
  }

  mode {
    global = true
  }

  labels {
    label = "com.docker.stack.namespace"
    value = var.stack_name
  }
  labels {
    label = "aisia.fr/component"
    value = "vllm-cloud"
  }

  depends_on = [terraform_data.vllm_cloud_guard]
}
