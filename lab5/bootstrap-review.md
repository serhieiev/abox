# Lab 5 bootstrap review · 2026-12-16

**Pre-deployment review.** See the [deployed result](evidence.md#2026-12-16--local-bootstrap). Local branch `codex/lab5-temporal` starts at [Abox v1.9.1](https://github.com/den-vasyliev/abox/tree/f3f1b575691de4d167172928ace295c81c315dd8). The public Flux artifact `ghcr.io/den-vasyliev/abox/releases-temporal-demo:1.9.1` reports that same Git revision. Both the tag filter and the fallback select 1.9.1. The observed manifest SHA-256 was `199798dde7baad4420187f1c72943811897aed225c8392d3abb87d2c0ddf9182`.

## What the saved plan creates

| OpenTofu resource | Target |
|---|---|
| `kind_cluster.this` | `lab5-temporal` on Podman, one control plane and two workers, `kindest/node:v1.37.0`, no fixed host port mappings |
| `module.flux_operator.kubernetes_namespace_v1.this[0]` | `flux-operator-bootstrap` |
| `module.flux_operator.helm_release.this` | Bootstrap chart 0.10.0, Flux Operator 0.64.0 |
| `kubectl_manifest.rsip` | `flux-system/releases-image` selects the OCI tag |
| `kubectl_manifest.rset` | `flux-system/releases` creates an OCIRepository and the CRD and workload Kustomizations |

The [plan script](plan.sh) sets a dedicated kubeconfig at `~/.kube/abox/kind-lab5-temporal`. Context is `kind-lab5-temporal`. State stays under this checkout's `bootstrap/terraform.tfstate`. The plan has five creates, zero changes and zero deletes. Review from the Abox root with `tofu -chdir=bootstrap show .terraform/lab5.tfplan`. Local plan SHA-256 is `c850e02bda561d6002d9e254bfb86dd3ace930169ff312e6f04dac695090f3eb`.

Flux subsequently reconciles the gateway, Substrate, kagent, AX, X-Ray, ego, Temporal, Matrix, the Application controller and Alwayson. The Alwayson release will initially wait for the local `lab5-charts` HelmRepository. The sample `demo-web` is a later manual step.

## What carried over from Lab 4

- The [published Lab 4 branch](https://github.com/serhieiev/abox/tree/466b24320efd726e836b34fe7f65c42aa4cae9d2) matched the local commit. Reused the kubeconfig change and the configured chat and reflection models. Adapted the build, registry and cpuset helpers from the local Lab 4 working files. The Temporal branch already includes public CA certificates and a shared X-Ray tenant. Lab 4 credentials, registry addresses, MAX code and actor IDs stay in Lab 4.
- The pinned Alwayson image is amd64. Cross-compiled [agent 945b8b6](https://github.com/triageagent-dev/alwayson/tree/945b8b66fd3ea38a84c0c3aab9d36df320962d36) with Go 1.27.4 and confirmed a static Linux AArch64 binary. This is the chosen lecture-day source. The [local build](build-arm64.sh) and replay subsequently passed.
- [Flux patches](patches.yaml) select the publisher's ARM64 Matrix digest at the same version and route only Alwayson to a local chart. [Registry setup](serve-arm64.sh) writes through loopback, exposes a read-only ClusterIP, populates both worker caches and creates the Flux chart source. AX pulls separately. Helm lint, a package with a test digest, the rendered Job shell and `kubectl kustomize` passed locally.
- [Model settings](values.yaml) use Gemini for chat, reflection and Temporal work. The leader reads the mounted key file. The spot has a placeholder and the AX gateway supplies the key. GitHub MCP is disabled for this Kubernetes demo. The initial placeholder was replaced before the [live retest](evidence.md#2026-12-16--gemini-authentication-and-temporal-restart-behavior). The ego 0.10.3 chart and Linux ARM64 image were available.

## Before applying

The shared VM was already stopped. It has 7 CPUs, 12 GiB of RAM and a 100 GiB virtual disk. The course recommends 16 GB of RAM. After VM startup, check available RAM, disk, active containers, existing cluster names and ports. Keep Labs 3 and 4 stopped. Recheck `cpuset` on the new workers with [the read-only check](cpuset.sh) before considering a runtime change. The Lab 4 override lived in `/run` and was temporary.

After review, use the saved plan with `KIND_EXPERIMENTAL_PROVIDER=podman` and the dedicated kubeconfig. Avoid the Codespaces `make run` path. During seeding use `ALWAYSON_SKIP_ANTHROPIC=1`, keep unrelated credentials out of the environment and provision the shared `alwayson` tenant. Check ego trace ingestion before testing RCA. Use the [Lab 5 launcher](ui.sh) with `--stay` for Studio and the service forwards.
