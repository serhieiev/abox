# Lab 4 evidence

All times are UTC. The Mac used the dedicated Lab 4 kubeconfig and context `kind-lab4-ax`. Task and actor UIDs changed between deployments.

## 2026-12-13–14 · Abox deployment

- Bootstrapped [Abox at `e5ee396`](https://github.com/den-vasyliev/abox/commit/e5ee3968ec8513e5c064afd7fb1c461a049d31c3) from `feat/ax-studio` on Podman-backed kind with a [dedicated kubeconfig](../bootstrap/cluster.tf) and separate OpenTofu state. OpenTofu added five resources. At 20:43, `kubectl --context kind-lab4-ax get nodes` showed all three ARM64 nodes Ready. Flux selected `releases-ax-studio` version `1.0.8`.
- On December 14, `kubectl -n alwayson logs job/alwayson-task` showed `exec format error` in the AX guest. After the [Task hook](../alwayson/chart/templates/task.yaml) selected a native ARM64 image, the Job completed at 18:38 and Helm revision 17 became Ready. The standalone Pod stayed Ready. The separate `ego:0.8.3` chart returned `not found`.

## 2026-12-13–14 · X-Ray tenant access

- **Standalone Pod.** On December 13 at 21:46, `kubectl -n alwayson logs deploy/alwayson -c alwayson` showed `Unauthorized` and `pipeline=false`. The Pod used a placeholder. After provisioning the non-admin `alwayson` identity and updating `alwayson/alwayson-xray`, the replacement Pod connected at 09:20 on December 14. The service lookup then reached X-Ray but returned `no maps registered`.
- **Known record.** The first reflection pass lacked its prompt. After seeding it in `mem.alwayson`, a chat request at 11:35:59–11:36:03 made Pod `alwayson-9f74c77f-fsrws` call `xray_get_graph_node`. The returned key `prompt:reflection-system-prompt`, workspace `global` and hash `b30d288c3984de00` matched the tenant record.
- **AX Task.** At 18:37:59, worker logs showed `Unauthorized` on `/mcp/t/alwayson-ate`. The Gateway used a separate placeholder. Created the tenant and its non-admin agent, updated `ax-system/alwayson-ate-xray` and seeded the same prompt. At 18:45:30, actor `881a61e4-97a4-474d-b69a-1a25958a1dbe` resolved the prompt in `mem.alwayson-ate`. Its logged record name matched the independent read of MemoryCell `n-ff61b5b16a89e9b7f922d49c8d9d11`.

## 2026-12-14 · Kubernetes and GitHub MCP

- **Kubernetes.** After fixing the [CA mount](../alwayson/standalone-ca.yaml) and replacing the placeholder Gemini key, the [standalone Pod](../alwayson/chart/templates/deployment.yaml) used ServiceAccount `alwayson`. The AX guest used `alwayson-actor`. Each chat called `k8s_pods_get` with only the namespace and Pod name. Both returned UIDs matching `kubectl --context kind-lab4-ax -n alwayson get pod <name> -o jsonpath='{.metadata.uid}'`.

| UTC | Caller | Pod in `alwayson` | Matching UID |
|---|---|---|---|
| 11:30:21 | Standalone Pod | `alwayson-9f74c77f-fsrws` | `dd465b83-f51f-4950-bf35-fa9c89274ad2` |
| 18:55:36 | AX actor `6b96693a-d34b-4d3f-9db3-60766b434e5a` | `alwayson-6cb746f58-2bn8w` | `9ade1a0b-5f2e-4712-bc6b-cc2e716e3474` |

- The first AX Pod lookup failed before tool dispatch with `API_KEY_INVALID`. Updating the Gateway’s Gemini credential and refreshing the actor allowed the same read. Kubernetes permissions stayed unchanged.
- **GitHub.** At 19:06 both agents rejected owner `serhieiev`. After [restricting GitHub MCP](https://github.com/serhieiev/alwayson/blob/a96541cd090662f4c726d6ddc1adf9277a2d2d2b/internal/mcp/server/gateway.go) to `get_file_contents` on `serhieiev/abox`, both reads reached GitHub and returned HTTP 401. Replaced the placeholders in `alwayson/alwayson-github` and `ax-system/alwayson-github` with the verified course credential, restarted the Pod and refreshed the actor.
- **Retest.** Pod `alwayson-5577f94df9-vfgl9` at 19:09:16 and AX actor `5dd1853a-1095-4aab-9407-c56870fb57ee` at 19:09:51 each made one `gh_get_file_contents` call. Both returned the sentence about INC-482 and the database pool check from row 4 of [the pinned Lab 3 summary](https://github.com/serhieiev/abox/blob/16f98e1eb7928071131a95b47fe85155caa5cfd0/lab3/assignment-status.md). Temporary AX debug access was then disabled.

## 2026-12-14 · AX and AX Studio

- The AX server and PostgreSQL ran in `ax-system`. Agent Substrate managed the sandbox through its API, controllers and workers. The [course launcher](../scripts/ax.sh) ran AX Studio on the Mac. Both the host CLI and Studio used `v0.4.0-rc.2`.
- At 19:20, ran `CLUSTER=lab4-ax AX_VERSION=v0.4.0-rc.2 AX_STUDIO_PORT=8080 make studio`. At 19:21–19:22, compared **Tasks → alwayson → Activity → Details** with `ax --context kind-lab4-ax -a default describe task alwayson`. Both showed Running, session/Task UID `de7504f0-23c9-4048-846d-ad3d873b749e`, actor UID `5c0cb395-9ac2-4f69-a4b6-3fb6e192ec7e` and image digest prefix `a7ba5ad3ac90`.

## 2026-12-14 · Sample sandbox and controllers

Used that same course Task as the sample. At 20:11–20:13, compared Kubernetes owner references and `kubectl logs --timestamps --since-time=2026-12-14T19:11:35Z` for the AX server, Substrate API, atelet and worker. The actor UID and worker IP tied the following observations to Helm revision 26.

| UTC | Component | Observed action |
|---|---|---|
| Before launch | WorkerPool controller | Reconciled `kagent-default` to one Ready worker. Owner references linked the WorkerPool to its Deployment, ReplicaSet and existing worker Pod `kagent-default-7965d96fb5-p4wbg`. |
| 19:11:43.775–19:11:43.965 | [AX TaskManager](https://github.com/google/ax/blob/v0.4.0-rc.2/internal/controller/task.go) and Substrate API | `CreateActor` produced a suspended actor. The API created the missing egress policy before AX requested resume. |
| 19:11:43.974–19:11:44.087 | Worker and atelet | `RestoreWorkload` and `Restore` succeeded on `lab4-ax-worker2`. The actor moved from `resuming` to `running`. |
| 19:11:44.666–19:11:45 | AX and Alwayson | AX reported `workspaceReady=true`. The guest then logged its MCP listener and Event cache sync. |
| 19:11:47 | Flux Helm controller | The `alwayson` HelmRelease reported `Ready=True` and `UpgradeSucceeded`. |

## 2026-12-14 · MAX scheduled report

- I enabled MAX with `--max-configmap=alwayson/alwayson-max-work` and `--max-identity-configmap=alwayson-max-identity`. Before resume, I recorded the AX-issued UIDs in the identity ConfigMap. The agent checked its launch Task UID before accepting the bound actor UID. Its [Role](../alwayson/max-store.yaml) allowed updates only to `alwayson-max-work`.
- Sent **cluster report in 5 min** to AX chat. The [chat tools](https://github.com/serhieiev/alwayson/blob/a96541cd090662f4c726d6ddc1adf9277a2d2d2b/internal/chat/max.go) dispatched `schedule_cluster_report(delay_minutes=5)`. The [controller](https://github.com/serhieiev/alwayson/blob/a96541cd090662f4c726d6ddc1adf9277a2d2d2b/internal/max/controller.go) bound work to the Task and actor UIDs.
- On the 22:45 run, `kubectl -n alwayson get cm alwayson-max-work -w -o json` showed `Pending → Running → Succeeded` for `report-ZUXDJZF4B3SWUMTVVDSMYT264O` at resource versions 178791, 179973 and 179974. At 22:50:19–22:50:29, `get_cluster_report` returned the matching ID and counts. Independent Kubernetes reads confirmed all 3 nodes Ready, 47 Ready and 2 completed Pods, 0 restarts and 7 retained warnings.
- After Helm revision 27 applied the [Lab 4 settings](../alwayson/lab4-values.yaml) and I upgraded the AX Task, I repeated the five-minute request in AX chat on port 8092. The work record matched the running Task `default/alwayson`, UID `95141f7f-7a91-49c8-938b-3dd66643530e`, and actor UID `23af5b81-d5c8-4ab3-94e8-8220d451440d` in the AX CLI.

| Work ID | Accepted UTC | Due UTC | Started UTC | Completed UTC |
|---|---|---|---|---|
| `report-DWR2KV7ELSLILFOVVXJFJLZAJ3` | 23:02:49.722913029 | 23:07:49.722913029 | 23:07:49.729026225 | 23:07:49.817354943 |

- At 23:16 I sent `get cluster report with id report-DWR2KV7ELSLILFOVVXJFJLZAJ3` in the same chat. The report succeeded on attempt 1, starting 6.113 ms after the deadline. It showed 3/3 nodes Ready, 47 Ready and 2 completed Pods out of 49, zero pending, failed or terminating Pods, zero container restarts and 4 retained Warning Event objects.
- A replacement actor could not retrieve the previous actor’s report. The ConfigMap retains work metadata, while the owning process holds the report body.
