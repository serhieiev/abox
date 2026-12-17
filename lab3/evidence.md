# Lab 3 evidence

## 2026-12-11 · Local bootstrap preparation

- **Source verified.** On the Mac, the checkout in `abox/` has origin `https://github.com/den-vasyliev/abox.git` and branch `kagent-1.0`. Local HEAD and the GitHub branch lookup both returned `b29cb3beda905af1594107a5eadd5c197cf3ea29`.
- **Target configured.** The local OpenTofu input `bootstrap/lab3.auto.tfvars` sets `cluster_name = "lab3-memory"`. The [bootstrap](../bootstrap/cluster.tf) uses it to name a kind cluster with one control plane and two workers.
- **Bootstrap validated.** Installed OpenTofu 1.13.11 on the Mac through Homebrew. In `abox/bootstrap/`, `tofu init -lockfile=readonly` and `tofu validate` succeeded. With `KUBECONFIG=/dev/null`, `tofu plan -refresh=false` showed `kind_cluster.this` named `lab3-memory`, node image `kindest/node:v1.37.0`, and 5 resources to add, 0 to change, 0 to destroy. This was a preview.
- **Flux source checked.** The [branch defaults](../bootstrap/variables.tf) select `oci://ghcr.io/den-vasyliev/abox/releases-kagent-1.0`. The [Flux configuration](../bootstrap/flux.tf) selects one matching numeric `major.minor.patch` tag and reconciles the CRDs before the application releases. The selected tag and digest still need to be observed after deployment.
- **Runtime checked.** On the Mac, `kind get clusters` through Podman listed only `alwayson-lab`. The running Podman VM reported 7 CPUs and 8192 MiB RAM. Docker CLI was absent from PATH. The [course quickstart](../README.md#quickstart) specifies Docker, about 4 CPUs and 16 GB of memory.
- **Cluster provisioning pending.** Use the dedicated Lab 3 kubeconfig/context for the deployment. The upstream [setup script](../scripts/setup.sh) explicitly selects the default kubeconfig before invoking the seed script.

## 2026-12-12 · Podman setup

- **Previous lab stopped.** The `alwayson-lab-control-plane` container reported `exited`. The three Mac lab agents and the `kind-alwayson-lab` port-forward stopped. After the image checks, Podman had zero running containers. The machine was stopped with its existing 8192 MiB allocation.
- **Fork verified.** Local HEAD and the [serhieiev/abox course branch](https://github.com/serhieiev/abox/tree/kagent-1.0) both resolved to `c47743a711ef96d39522fb0b477f711e4e737606`. The patch adds `podman-run` and `podman-alwayson` and keeps the upstream Flux OCI source.
- **Bootstrap preview.** OpenTofu validation succeeded. The plan targeted `lab3-memory` with its own kubeconfig under `~/.kube/abox/` and reported 5 additions, 0 changes and 0 deletions.
- **Agent image verified on Mac.** Podman 5.8.1 built and exported `docker.io/library/alwayson-incluster:dev` for `linux/arm64` (local image ID `f72ad4ed025b`). Its archive contained the expected tag. An offline disposable container confirmed that the entrypoint, agent and both MCP binaries were executable.
- **Pending.** Size and start the VM for the course workload, then run `make podman-run CLUSTER=lab3-memory` from the fork checkout. Cluster readiness, Flux reconciliation, loading the image onto the nodes, the agent rollout and tenant calls all require the live cluster.

## 2026-12-12 · Ready for bootstrap approval

- **Runtime verified.** At the learner’s requested size, `podman-machine-default` reported running with 12288 MiB and 7 CPUs. The Podman server answered with version 5.8.1. No containers were running, and `alwayson-lab-control-plane` remained exited.
- **Plan previewed.** With the fork’s bootstrap arguments, OpenTofu proposed 5 additions, 0 changes and 0 deletions. The plan includes the three-node `lab3-memory` cluster using `kindest/node:v1.37.0`, its dedicated kubeconfig, the Flux bootstrap namespace and Helm release, and the two manifests for the course OCI release stream. Applying the plan awaits the learner’s interactive approval.

## 2026-12-12 · Bootstrap applied and X-Ray ready

- The learner’s terminal reported 5 resources added and seed completion. The kagent OpenAI credential, alwayson Gemini credential and X-Ray agent token were seeded with placeholders.
- All three nodes in `kind-lab3-memory` reported Ready on Kubernetes v1.37.0. Flux fetched release `1.0.1@sha256:a9a8f9de27f03243115eaa09dc03ab1a7d1c37b2e0243aa23db5a3fd5c12cea4` from the course OCI repository.
- The X-Ray Helm release and Deployment became ready. The running image was `ghcr.io/triageagent-dev/xray:v2.12.0`, digest `sha256:4ce7cc0e2d2da18d1edbbe3fe6ae7eb7f843470e768754d9364fb1c5de4e7370`. The embedder was ready. The xray Service on port 80 had a ready endpoint and its /healthz returned ok through the Kubernetes API Service proxy.
- Full Abox reconciliation was partial at this check. Flux reported the ego 0.8.3 chart missing from its OCI location. Substrate and kagent were waiting on dependencies. Tenant authentication and an agent-initiated call remain pending.

## 2026-12-12 · Tenant authentication verified

- X-Ray had records for tenant `lab3-memory` and agent `lab3-agent`. The read-only helper authenticated to `/mcp/t/lab3-memory` and listed 12 tools. Anonymous initialization on that same endpoint returned HTTP 401.
- All three nodes were Ready, X-Ray was 2/2, and the Substrate and kagent Helm releases had succeeded. The overall releases Kustomization was still blocked on ego.
- The alwayson namespace had no Deployment. The checked-out standalone manifest still targeted `/mcp/t/alwayson`. The next checkpoint is an in-cluster agent call to the verified tenant endpoint. Memory exercises are pending.

## 2026-12-12 · Agent image available on all nodes

- The Mac kind CLI v0.30.0 failed during image import because the node's containerd v2.3.4 reports effective config version 4. Upgraded the CLI to v0.33.0 and retried the same Podman image archive.
- Confirmed image ID `sha256:f72ad4ed025bad5eb61cea2386f12a4f42eb895c65183841398cfb6b3838c853` via CRI on both workers and the control plane. The alwayson-xray Secret matches the saved lab agent token. The staged manifest points to the lab3-memory tenant and notes map.
- Deployment apply and successful Pod tool-call evidence remain pending.

## 2026-12-12 · In-cluster agent tool call verified

- Pod `alwayson-58bb65b8d-tgtsv` was 1/1 Ready on `lab3-memory-worker`. It connected to the tenant endpoint. Its initial `search_graph` on `mem.lab3-memory` returned the tool error `no maps registered`; a success-only log filter hid the attempt.
- A tenant client on the Mac created a disposable `lab3-pod-read-check` note with a one-hour TTL. X-Ray returned `mem.lab3-memory//memory/20261212T212758.649Z-lab3-pod-read-check.md::20261212T212758.649Z-lab3-pod-read-check`.
- A read through the alwayson Service API triggered the agent process to call X-Ray. At 21:28:08 UTC, the Pod logged successful `get_graph_node` and `get_graph_impact` calls for that exact qualified name, both in 2 ms. This verifies the agent-to-tenant path. A fresh conversation recalling observations and selective forgetting remain pending.

## 2026-12-12 · Gemini chat verified from the Pod

- Updated the alwayson-gemini Secret from the existing Mac lab credential. The first chat request from the restarted Pod failed TLS certificate verification. Added the public CA bundle to the Abox runtime image, rebuilt it with Podman, and rolled out the Deployment on kind-lab3-memory.
- Sent a fresh marker through the alwayson Service chat API. The Pod returned the exact requested text `LAB3-GEMINI-f9d41d1b` and a `done` event from `gemini-3-flash-preview`. The chat emitted no tool events. The agent-written memory exercise is next.

## 2026-12-12 · INC-482 memory exercise verified

- The in-cluster agent logged two chat-initiated X-Ray writes at 21:52:10 and 21:55:40 UTC, then an X-Ray recall at 21:56:29 UTC. The UI returned the handoff and the open database pool check.
- At 21:57:05 UTC the agent called both xray_forget and xray_remember. The UI subsequently displayed a Gemini daily free-tier quota error. A read-only tenant check found four memory nodes and accounted for all four. The two incident records were the preserved checkout timeline and a new note ruling out pool saturation. The open investigation reminder was absent.
