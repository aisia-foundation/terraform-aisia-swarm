# Terraform >= 1.7. Aucun cluster ni démon réel.
mock_provider "docker" {}
mock_provider "random" {}

run "no_gpu_by_default" {
  command = plan
  assert {
    condition     = length(docker_service.ollama_cloud) == 0 && length(docker_service.vllm_cloud) == 0
    error_message = "Aucun service d'inférence GPU ne doit être activé par défaut."
  }
}
