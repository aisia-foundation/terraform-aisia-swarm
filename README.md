<!-- GENERATED:09_publications:start -->
<!--
  GÉNÉRÉ — ne pas éditer à la main.
  Source: scripts/generate/09_publications.py
  Régénérer: python3 scripts/aisia.py regen
  Gate deploy: python3 scripts/release/deploy.py <ver> --mode docs
-->

# terraform-aisia-swarm

> **v6.14.52** — module cœur — déployer AISIA sur Docker Swarm existant

## Cœur d'AISIA (identité produit)

**AISIA** signifie **Artificial Intelligence Smart Integration Architecture**.

AISIA est le **chef d'orchestre IA local-first** en **SaaS, BaaS et PaaS** : une requête entre, le meilleur modèle (local ou cloud) exécute, la réponse sort traçable et gouvernée. Déploiement Terraform sur AWS, Azure, Google Cloud, OVH ou Scaleway — ou instance opérée.

**Fonction première** : orchestrer chaque requête IA en **local-first** (Ollama sur cluster)
puis cloud si nécessaire — via `BanditRouter`, pas un simple reverse-proxy.

**Différenciation** : orchestration local-first — pas un proxy LLM stateless, et pas un proxy d'adresses IP. Le nombre de modèles du tableau est un catalogue daté, pas le nombre de modèles utilisables.

| vs proxy LLM | AISIA |
|--------------|-------|
| 1 provider fixe | **174** moteurs IA |
| Catalogue modèles | **7551** modèles en référence (sans doublon, cloud et local) |
| Modèles locaux configurés (`enabled: true`) | **26** / 103 catalogués |
| Stateless | Qdrant + audit AI Act + multi-tenant |
| SaaS opaque | Déployable Swarm/K8s |

Documentation : [aisia.fr/docs](https://aisia.fr/docs)

Pages publiques : [passerelle IA](https://aisia.fr/passerelle-ia) ·
[proxy LLM](https://aisia.fr/proxy-llm) ·
[comparatif des passerelles](https://aisia.fr/comparatifs/passerelles-llm) ·
[alternative à OpenRouter](https://aisia.fr/alternatives/openrouter) ·
[Claude Code, Cursor, VS Code](https://aisia.fr/integrations/claude-code-cursor-vscode) ·
[produit](https://aisia.fr/produit) ·
[tarifs](https://aisia.fr/pricing) ·
[API](https://aisia.fr/docs/api) ·
[MCP](https://aisia.fr/mcp)

AISIA n'a pas d'organisation sur Hugging Face. Le monolithe produit n'est pas un dépôt public.

```mermaid
flowchart LR
  App[Application] --> AISIA[AISIA orchestration]
  AISIA --> Local[Ollama local]
  AISIA --> Cloud[Providers cloud]
```


---
<!-- GENERATED:09_publications:end -->

## À propos d'AISIA

AISIA = orchestration d'IA **souveraine, local-first, multi-providers**. Elle route
chaque requête IA vers le meilleur modèle (cloud **ou** local) au meilleur coût,
sans lock-in, en gardant la maîtrise des données (RGPD/EU AI Act). **Problèmes
résolus** : coûts LLM (routage cost-aware + modèles locaux), lock-in
(providers unifiés + fallback), souveraineté (on-prem/cloud souverain, audit),
fiabilité (HA Swarm multi-nœuds), multi-tenant (SaaS/BaaS/PaaS).

> AISIA est une solution **propriétaire** (brevet / dépôt INPI). Ce module documente
> **comment déployer/exploiter** la plateforme, pas son architecture interne ni sa conception.

Publié sur le Terraform Registry sous `aisia-foundation/swarm/aisia`.

## Architecture des services

| Service | Mode Swarm | Tier-aware | Image |
|---------|-----------|------------|-------|
| `<stack>_api` | GLOBAL (1/nœud worker api) | Non (global scale) | `registry/aisia:tag` |
| `<stack>_agent` | GLOBAL (+ contrainte GPU opt.) | Non (global scale) | `registry/aisia:tag` |
| `<stack>_bot` | REPLICATED | Oui | `registry/aisia:tag` |
| `<stack>_frontend` | REPLICATED | Oui | `registry/aisia-frontend:tag` |

Tous les services partagent un réseau **overlay attachable** (`<stack>_name`).
L'exposition publique passe par **Traefik** (labels service-level, mode Swarm).

## Usage

```hcl
provider "docker" {
  host = "ssh://user@swarm-manager.example.com"  # Swarm manager
}

module "aisia" {
  source  = "aisia-foundation/swarm/aisia"
  version = "6.14.52"

  image_tag  = "v6.14.52"
  stack_name = "aisia"
  tier       = "saas"     # free | saas | baas | paas
  domain     = "client.aisia.fr"
  api_domain = "api.client.aisia.fr"

  placement_api      = ["node.labels.aisia-role == api"]
  placement_frontend = ["node.labels.aisia-role == frontend"]

  update_parallelism = 1
  update_delay       = "60s"
}
```

Voir [`examples/basic`](./examples/basic) pour un exemple complet.

## Tiers & scaling

Le `tier` dérive les bornes de réplicas par défaut (surcharge possible) :

| tier | bot replicas | frontend replicas |
|------|-------------|-------------------|
| free | 1 | 1 |
| saas | 1 | 2 |
| baas | 2 | 2 |
| paas | 2 | 4 |

L'API et l'agent sont en mode **GLOBAL** (une tâche par nœud satisfaisant les contraintes
de placement) — ils scalent automatiquement avec le cluster.

## Rolling update AISIA

Bonne pratique (un `--parallelism` élevé avec `--force`
sur un grand cluster peut provoquer une cascade I/O) :

```
update_parallelism = 1   # jamais >= 2 avec --force
update_delay       = "60s"
failure_action     = "rollback"
order              = "stop-first"
```

## Inputs

| Nom | Type | Défaut | Description |
|-----|------|--------|-------------|
| `docker_host` | string | `unix:///var/run/docker.sock` | URL du Swarm manager (informationnel — configurer le provider en amont) |
| `stack_name` | string | `aisia` | Préfixe des services Swarm |
| `image_registry` | string | `registry.aisia.fr` | Registry des images AISIA |
| `image_tag` | string | `v6.14.52` | Tag d'image (manifest multi-arch requis) |
| `image_frontend_name` | string | `aisia-frontend` | Nom de l'image frontend |
| `domain` | string | `""` | Domaine public frontend (vide = pas de labels Traefik) |
| `api_domain` | string | `""` | Domaine API (vide = `api.<domain>` si domain fourni) |
| `tier` | string | `saas` | `free`/`saas`/`baas`/`paas` — pilote le scaling |
| `bot_replicas` | number | `null` | Replicas bot (null = dérivé du tier) |
| `frontend_replicas` | number | `null` | Replicas frontend (null = dérivé du tier) |
| `gpu_enabled` | bool | `false` | Contrainte GPU sur l'agent (`node.labels.gpu == true`) |
| `extra_env` | map(string) | `{}` | Variables d'env supplémentaires (tous services backend) |
| `placement_api` | list(string) | `["node.role == worker"]` | Contraintes placement API |
| `placement_agent` | list(string) | `["node.role == worker"]` | Contraintes placement agent |
| `placement_bot` | list(string) | `["node.role == worker"]` | Contraintes placement bot |
| `placement_frontend` | list(string) | `["node.role == worker"]` | Contraintes placement frontend |
| `update_parallelism` | number | `1` | Tâches mises à jour en parallèle (toujours 1) |
| `update_delay` | string | `"60s"` | Délai entre lots de rolling update |
| `network_driver` | string | `"overlay"` | Driver réseau Docker |
| `ollama_cloud_image` | string | `""` | Image Ollama du service cloud GPU (à épingler sur une version officielle) ; vide = absent |
| `vllm_cloud_image` | string | `""` | Image vLLM du service cloud GPU (à épingler) ; vide = absent |
| `vllm_cloud_model` | string | `""` | Modèle à poids ouverts servi par vLLM (obligatoire si `vllm_cloud_image`) |
| `gpu_model_store_path` | string | `"/var/lib/aisia/models"` | Magasin de modèles sur les nœuds GPU (disque local, jamais NFS) |
| `vllm_cloud_tensor_parallel` | number | `1` | GPUs de répartition vLLM (`--tensor-parallel-size`) |
| `placement_ollama_cloud` | list(string) | `["node.labels.aisia.ollama_cloud == yes"]` | Contraintes de placement Ollama cloud |
| `placement_vllm` | list(string) | `["node.labels.aisia.vllm == yes"]` | Contraintes de placement vLLM cloud |

## Outputs

| Nom | Description |
|-----|-------------|
| `stack_name` | Nom du stack Swarm déployé |
| `network_id` | ID du réseau overlay |
| `network_name` | Nom du réseau overlay |
| `api_service_name` | Nom du service API Swarm |
| `bot_service_name` | Nom du service bot Swarm |
| `agent_service_name` | Nom du service agent Swarm |
| `frontend_service_name` | Nom du service frontend Swarm |
| `public_url` | URL publique frontend (`https://<domain>` si fourni) |
| `api_url` | URL publique API (`https://<api_domain>` si fourni) |
| `tier` | Tier d'exploitation appliqué |
| `effective_bot_replicas` | Replicas bot effectifs (après dérivation tier) |
| `effective_frontend_replicas` | Replicas frontend effectifs (après dérivation tier) |
| `deploy_id` | ID unique de déploiement Terraform (label de traçabilité) |
| `ollama_cloud_url` | URL interne du service Ollama cloud GPU (vide si désactivé) |
| `vllm_cloud_url` | URL interne du service vLLM cloud GPU, API compatible OpenAI (vide si désactivé) |

## Inférence locale GPU (v6.14.50)

Services **optionnels** (désactivés par défaut) pour les modèles à poids ouverts sur les workers GPU provisionnés par les modules cloud (`gpu_pools`) : `ollama_cloud_image` et/ou `vllm_cloud_image` créent un service **global** placé par `node.labels.aisia.ollama_cloud == yes` et `node.labels.aisia.vllm == yes` (étiquettes posées avec la sortie `gpu_swarm_label_commands` du module cloud). Les modèles sont lus sur le disque local du nœud (`gpu_model_store_path`), jamais NFS. Transmettre le profil matériel avec `extra_env = module.<cloud>.aisia_env` (`AISIA_HARDWARE_PROFILE`). Quand un service est créé, le module pose lui-même `OLLAMA_CLOUD_HOST` / `VLLM_CLOUD_URL` / `VLLM_CLOUD_MODEL` sur l'application (tier « cloud » du routage local-first, lu seulement s'il répond ; sans service, aucune variable). Les images ne sont pas imposées : à épingler sur une version officielle vérifiée. Non prouvé sans déploiement réel : accès GPU effectif des conteneurs et démarrage de vLLM.

## Prérequis

- Docker Swarm initialisé (`docker swarm init`) avec workers joints.
- Provider `kreuzwerker/docker` configuré avec `host` pointant vers le manager.
- **Traefik** déployé et attaché au réseau overlay si `domain` est fourni
  (mode SwarmProvider recommandé ; lire labels au niveau service).
- Images `registry.aisia.fr/aisia:<tag>` et `registry.aisia.fr/aisia-frontend:<tag>`
  disponibles — manifest multi-arch `arm64 + amd64` obligatoire sur cluster hybride.
- Nœuds labellisés (`aisia-role=api`, `aisia-role=frontend`) si `placement_*`
  personnalisés.

## Parité avec terraform-aisia-cluster

| Fonctionnalité | terraform-aisia-cluster (K8s) | terraform-aisia-swarm (Swarm) |
|----------------|-------------------------------|-------------------------------|
| API HA | Deployment + HPA | docker_service global |
| Réseau | Namespace + Service ClusterIP | docker_network overlay |
| Exposition | Ingress + cert-manager | Traefik labels |
| Scaling API | HPA CPU-based | Scale cluster (add workers) |
| Scaling bot/frontend | HPA | replicas tier-based |
| Rolling update | `strategy: RollingUpdate` | `update_config` parallelism=1 |
| Rollback | `kubectl rollout undo` | `rollback_config` auto |

## Requirements

| Name | Version |
|------|---------|
| terraform / opentofu | >= 1.5.0 |
| kreuzwerker/docker | >= 3.0.2 |
| hashicorp/random | >= 3.5.0 |

## Checklist publication registry

- [ ] repo GitHub nommé `terraform-aisia-swarm`
- [ ] `tofu fmt -check` OK (module + examples)
- [ ] `tofu validate` OK (module + examples)
- [ ] README inputs/outputs/usage + examples présents
- [ ] LICENSE MPL-2.0 présent
- [ ] tag git `v6.14.52` poussé
- [ ] repo connecté sur registry.terraform.io (Publish Module)

## Licence

MPL-2.0 — voir [LICENSE](./LICENSE).

## Référence des variables & sorties (auto-générée)

<!-- BEGIN_TF_DOCS -->
### Inputs (parité `variables.tf`)

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `docker_host` | `string` | `"unix:///var/run/docker.sock"` | — |
| `stack_name` | `string` | `"aisia"` | Nom du stack Docker Swarm — préfixe des services (aisia_api, aisia_bot…). Doit correspondre au nom passé à 'docker stack deploy'. |
| `image_registry` | `string` | `"registry.aisia.fr"` | Registry des images AISIA (ex. registry.aisia.fr ou ghcr.io/aisia). |
| `image_tag` | `string` | `"v6.14.52"` | Tag d'image AISIA à déployer (ex. v6.14.52). Doit être un manifest multi-arch (arm64 + amd64). |
| `image_frontend_name` | `string` | `"aisia-frontend"` | Nom de l'image frontend (sans registry ni tag). Ex. 'aisia-frontend' → registry/aisia-frontend:tag. |
| `domain` | `string` | `""` | Domaine public de l'instance (ex. client.aisia.fr). Vide = pas de labels Traefik auto-générés. |
| `api_domain` | `string` | `""` | Sous-domaine de l'API REST AISIA. Vide = 'api.<domain>' si domain est fourni, sinon désactivé. |
| `tier` | `string` | `"saas"` | Tier d'exploitation : free | saas | baas | paas. Pilote les réplicas par défaut du bot et du frontend. |
| `bot_replicas` | `number` | `null` | Replicas du service bot. null = dérivé du tier (free/saas→1, baas/paas→2). |
| `frontend_replicas` | `number` | `null` | Replicas du service frontend. null = dérivé du tier (free→1, saas→2, baas→2, paas→4). |
| `placement_api` | `list(string)` | `["node.role == worker"]` | Contraintes de placement Swarm pour l'API (mode global). Ex. ['node.labels.aisia-role == api']. |
| `placement_agent` | `list(string)` | `["node.role == worker"]` | Contraintes de placement pour l'agent (mode global). |
| `placement_bot` | `list(string)` | `["node.role == worker"]` | Contraintes de placement pour le bot (mode replicated). |
| `placement_frontend` | `list(string)` | `["node.role == worker"]` | Contraintes de placement pour le frontend (mode replicated). Ex. ['node.labels.aisia-role == frontend']. |
| `gpu_enabled` | `bool` | `false` | Ajoute la contrainte 'node.labels.gpu == true' sur le service agent (nœuds équipés d'un GPU). |
| `network_driver` | `string` | `"overlay"` | Driver réseau Docker (overlay recommandé pour Swarm multi-nœuds). |
| `update_parallelism` | `number` | `1` | Tâches mises à jour en parallèle. Règle AISIA : toujours 1 (jamais >= 2 --force ; un parallélisme élevé peut cascader en I/O). |
| `update_delay` | `string` | `"60s"` | Délai entre chaque lot de rolling update (ex. '60s', '2m'). |
| `extra_env` | `map(string)` | `{}` | Variables d'environnement supplémentaires injectées dans tous les services backend AISIA. |
| `ollama_cloud_image` | `string` | `""` | Image Ollama du service cloud GPU (à épingler sur une version officielle vérifiée). Vide = service absent. |
| `vllm_cloud_image` | `string` | `""` | Image vLLM (serveur compatible OpenAI) du service cloud GPU, à épingler sur une version officielle vérifiée. Vide = service absent. |
| `vllm_cloud_model` | `string` | `""` | Modèle à poids ouverts servi par vLLM (identifiant du dépôt de modèles). Obligatoire si vllm_cloud_image est renseignée. |
| `vllm_cloud_tensor_parallel` | `number` | `1` | Nombre de GPU sur lesquels vLLM répartit le modèle (--tensor-parallel-size) ; en général le nombre de GPU du nœud (profil <classe>-x<n>). |
| `gpu_model_store_path` | `string` | `"/var/lib/aisia/models"` | Chemin du magasin de modèles sur les nœuds GPU : disque LOCAL du nœud, jamais NFS (valeur de la sortie gpu_model_store_path des modules cloud). |
| `placement_ollama_cloud` | `list(string)` | `["node.labels.aisia.ollama_cloud == yes"]` | Contraintes de placement du service Ollama cloud GPU (mode global). |
| `placement_vllm` | `list(string)` | `["node.labels.aisia.vllm == yes"]` | Contraintes de placement du service vLLM cloud GPU (mode global). |

### Outputs (parité `outputs.tf`)

| Name | Description |
|------|-------------|
| `stack_name` | Nom du stack Docker Swarm déployé. |
| `network_id` | ID du réseau overlay AISIA créé. |
| `network_name` | Nom du réseau overlay AISIA. |
| `api_service_name` | Nom du service Docker Swarm de l'API AISIA. |
| `bot_service_name` | Nom du service Docker Swarm du bot AISIA. |
| `agent_service_name` | Nom du service Docker Swarm de l'agent AISIA. |
| `frontend_service_name` | Nom du service Docker Swarm du frontend AISIA. |
| `public_url` | URL publique du frontend (si domain fourni). |
| `api_url` | URL publique de l'API REST (si domain fourni). |
| `tier` | Tier d'exploitation appliqué. |
| `effective_bot_replicas` | Nombre de replicas effectif du bot (après dérivation tier). |
| `effective_frontend_replicas` | Nombre de replicas effectif du frontend (après dérivation tier). |
| `deploy_id` | ID unique de ce déploiement Terraform (stable par stack_name, utile pour le debugging). |
| `ollama_cloud_url` | URL interne (réseau overlay) du service Ollama cloud GPU ; vide s'il est désactivé. |
| `vllm_cloud_url` | URL interne (réseau overlay) du service vLLM cloud GPU (API compatible OpenAI) ; vide s'il est désactivé. |
<!-- END_TF_DOCS -->

<!-- TF-MODULE-DOCS:09_publications -->
## Documentation AISIA

- **Documentation produit** : [aisia.fr/docs](https://aisia.fr/docs)
- **Référence API** : [aisia.fr/docs/api](https://aisia.fr/docs/api)
- **Provider Terraform** : [aisia-foundation/aisia](https://registry.terraform.io/providers/aisia-foundation/aisia/latest/docs)
- **Guide d'implémentation** : [getting-started](https://registry.terraform.io/providers/aisia-foundation/aisia/latest/docs/guides/getting-started)
- **Version du module** : **v6.14.52**

<!-- TF-REGISTRY-STATUS -->
## Version et registre public

Cette page documente la version **v6.14.52**, commune au provider et aux modules. La page du registre indique la dernière version publiée.

| Artefact | Registre public |
|----------|-----------------|
| Provider `aisia-foundation/aisia` | [page du registre](https://registry.terraform.io/providers/aisia-foundation/aisia/latest/docs) |
| Module `terraform-aisia-cluster` (`aisia-foundation/cluster/aisia`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/cluster/aisia/latest) |
| Module `terraform-aisia-swarm` (`aisia-foundation/swarm/aisia`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/swarm/aisia/latest) |
| Module `terraform-aws-aisia` (`aisia-foundation/aisia/aws`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/aisia/aws/latest) |
| Module `terraform-azure-aisia` (`aisia-foundation/aisia/azure`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/aisia/azure/latest) |
| Module `terraform-google-aisia` (`aisia-foundation/aisia/google`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/aisia/google/latest) |
| Module `terraform-ovh-aisia` (`aisia-foundation/aisia/ovh`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/aisia/ovh/latest) |
| Module `terraform-scaleway-aisia` (`aisia-foundation/aisia/scaleway`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/aisia/scaleway/latest) |

Une version publiée ne dit pas que le produit est complet.

**Niveau de preuve** : seuls `terraform validate` et `terraform plan` sont visés par la preuve ; **aucun `apply` réel** n'a été exécuté sur un cloud (un `apply` sur AWS, Azure et Google est décidé depuis le 2026-11-30 et attend les comptes et le plafond de dépense du fondateur). Preuve reproductible : `scripts/ops/terraform_plan_proof.py --execute` (rapport daté par exemple de module ; un `plan` non rejoué ou qui exige des identifiants reste NON TESTÉ ou ÉCHOUÉ, jamais présenté comme réussi).

