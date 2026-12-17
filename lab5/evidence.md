# Lab 5 evidence

The first five screenshots show the original run and retained chat history at 21:43–21:44 UTC. The [recovery and replay](#recovery-and-replay) screenshots were captured live. Temporal and AX Studio display Warsaw time (UTC+1).

## 2026-12-16 · Local bootstrap

Times are UTC. The Mac used `kind-lab5-temporal` with its dedicated kubeconfig. [Bootstrap review](bootstrap-review.md) records the inputs. No workload was deployed to an earlier lab.

| Time | Caller and check | Result |
|---|---|---|
| 11:30–11:32 | Mac operator, OpenTofu apply of the reviewed plan, then `kubectl get nodes` | 5 created, 0 changed, 0 destroyed. One control plane and two workers Ready on Kubernetes v1.37.0. |
| 11:31 | Mac operator, course `scripts/seed.sh` with Anthropic federation disabled | Created the certificate pools, database credentials, Matrix config, Temporal gateway and ego tokens. Gemini started with a placeholder. |
| 11:32–11:35 | Mac operator, [Podman build](build-arm64.sh), [registry](serve-arm64.sh) and Flux | ARM64 smoke test passed for Alwayson, AX, shell and both MCP binaries. The first worker pull hit connection refused just after the registry Pod became Ready. [Retried through the Service](finish-registry.sh) after propagation. Both worker caches verified digest `sha256:d9102e4e5f02a31ce5e6c8b7b65c8aad2995484fccd6a66f6b34614178342537`. Flux pulled chart `0.13.2-lab5.1`. |
| 11:35 | Mac operator, [cpuset check and repair](cpuset.sh) with `--include-kagent` | Delegation was missing at the VM user slice. With only Lab 5 nodes running, applied a runtime systemd override and enabled the controller on empty parent cgroups. Retest showed CPUs 0–6, NUMA node 0 on all three AX workers and the kagent worker. Recheck after VM restart. |
| 11:35–11:37 | Mac operator, `kubectl get helmreleases -A`, Flux Kustomizations and AX CLI | All 12 releases Ready including ego 0.10.3. Flux applied `1.9.1@sha256:199798dde7baad4420187f1c72943811897aed225c8392d3abb87d2c0ddf9182`. AX listed gateway `default/alwayson-agent` with three egress rules. No standing AX Task. |

### X-Ray and agent

The Mac provisioned the non-admin `alwayson` agent and tenant through the Lab 5 X-Ray admin endpoint. Verified matching keys in the leader and gateway paths in memory. At 11:35:10 Pod `alwayson-7c69646c-hcb9b` connected to X-Ray and Kubernetes MCP. The initial `search_graph` reported `no maps registered`. The leader seeded reflection and chat prompts at 11:35:14 and 11:35:18. A subsequent in-Pod `GET /api/services?refresh=true&limit=1` returned one of 27 services with no fallback note. At 11:38 the tenant's `search_graph` and `get_graph_node` returned both prompts in `mem.alwayson`, matching the chart files. The optional `skills` map was absent.

### Temporal

The CLI in `deployment/temporal` ran `temporal workflow list -o json` and `temporal workflow show --workflow-id <id> -o json`. The UI API on port 8233 independently returned both IDs as Running. Each `LoopWorkflow` recorded `EVENT_TYPE_TIMER_STARTED` at event 6.

| Workflow ID | Run ID | Started UTC | First timer |
|---|---|---|---|
| `alwayson-reflection-loop` | `2e5b0eba-1e0a-48fb-800e-1aae890e30f0` | 11:35:14.990 | 600 s |
| `alwayson-reasoning-loop` | `5bea331f-896d-438d-a5db-2ef89c017cf2` | 11:35:15.019 | 1800 s |

Both original Run IDs were still Running after the leader restart. The completed RCA and its child appear in the same list.

![Temporal workflow list with both running loops and the later demo-web investigation](screenshots/temporal-workflows.jpg)

The [local launcher](ui.sh) keeps the forwarding session open. After the first detached attempt lost all forwards, the second run returned HTTP 200 from Temporal, Matrix, Cinny, ego, Alwayson and AX Studio in a separate shell.

## 2026-12-16 · Gemini authentication and Temporal restart behavior

At 11:36:16 the leader's reflection call reported `API_KEY_INVALID`. The operator used the [local key helper](gemini.py) to update and verify both Lab 5 Secrets. The replacement Pod `alwayson-67bdbdc4b6-pmnlg` started at 11:41:15 on `kind-lab5-temporal`.

- **Reflection retest.** The leader's own reflection pass started at 11:42:15, saved memory at 11:42:33 and logged `reflection pass done` with `gemini-3.1-flash-lite` at 11:42:34. This pass ran independently of the Temporal timer.
- **Chat and Kubernetes MCP.** At 11:44:07–11:44:10 the Mac called `POST /api/chat` through the Alwayson UI forward, asking for the Pod selected by `app=temporal` in namespace `temporal`. The leader used `k8s_resources_list` and `k8s_resources_get`. The stream ended with `done` from `gemini-3.5-flash-lite`. The response and `kubectl --context kind-lab5-temporal -n temporal get pods -l app=temporal -o json` agreed on `temporal-fdfbfd9d-l7z7q`, UID `e593c39d-9100-49c9-a5fb-9e322cbefedf` and `Ready=True`. Matrix-backed chat history contained the same UID.
- **Temporal.** The CLI still listed the two original Run IDs above. In both histories, event 7 received the leader's `loop` signal at 11:41:16 UTC. Event 11 canceled the timer from event 6. Event 12 started a new timer for 600 or 1800 seconds. The [course loop implementation](https://github.com/triageagent-dev/alwayson/blob/945b8b66fd3ea38a84c0c3aab9d36df320962d36/internal/durable/workflows.go#L574-L598) restarts the wait when settings arrive.

The chat pane preserves the earlier Pod UID and readiness check. The issue pane shows the later incident.

![Alwayson chat returns the Temporal Pod UID and Ready condition alongside open issue iss-25](screenshots/alwayson-issue-chat.jpg)

## 2026-12-16 · demo-web incident and root cause analysis

All times are UTC. The Mac used `kind-lab5-temporal`. The leader was `alwayson/alwayson-67bdbdc4b6-pmnlg`.

| Time | Caller and action | Observation |
|---|---|---|
| 21:30:24 | Mac operator, `kubectl --context kind-lab5-temporal -n default apply -f alwayson/demo/demo-web.yaml` | Created the [course Deployment and Application](../alwayson/demo/demo-web.yaml). The Application selected the Deployment by label `app=demo-web`. The controller reported `Ready=False`, `ComponentsNotReady`, `0/1`. The leader logged the transition and displayed `ApplicationNotReady`. |
| 21:30:25–26 | kubelet on `lab5-temporal-worker2`, `kubectl -n default get events -o json` | The registry returned `NotFound` for `nginx:no-such-tag`. Warning `demo-web-6768749f44-t4rc9.18f1d947248cf7d4` concerned Pod UID `8fe2973d-0d89-4313-997d-c3231b1d70be`. Then came `ErrImagePull` and `ImagePullBackOff`. |
| 21:30:27–31 | Leader logs, `GET /api/events` and `GET /api/issues?service=demo-web&status=open` | The same Warning name appeared in the informer log and issue `iss-25`. The analyzer logged one new issue and two updates. The decision model kept the starting severity `critical` with `changed=false`. |
| 21:31:00–01 | Operator through Alwayson chat, `POST /api/chat` | No prior RCA was running. The chat engine called `start_rca` once with namespace `default`, object `Deployment/demo-web` and `watch=false`. The [object-based naming rule](https://github.com/triageagent-dev/alwayson/blob/945b8b66fd3ea38a84c0c3aab9d36df320962d36/internal/durable/leader.go#L449-L456) accounts for the `rca-auto-` prefix. |
| 21:31:05–07 | AX CLI, `ax --context kind-lab5-temporal -a default get tasks`, and Temporal | Task `ao-rca-53fa61483a` moved from Resuming to Running. The child started on the queue named exactly like this Task. |
| 21:31:33–38 | Chat reply, Temporal event histories and AX Studio → Tasks → Activity | The first hypothesis identified the nonexistent nginx tag. The child completed at 21:31:37.310 and the parent at 21:31:38.261. AX Studio showed Suspended. |
| 21:32:10 | Mac operator, `GET /api/durable/rca/rca-auto-default-deployment-demo-web`, Pod, Application and issue recheck | RCA state `done` with seven steps. The report recommended changing the image tag. The Pod still showed `ErrImagePull`, the Application was `0/1` and `iss-25` was open. |

**Prompt sent once**

> Start one RCA for demo-web in namespace default (issue iss-25) using start_rca. Delegate to a spot, return the workflow ID and first hypothesis. Do not start a watch or change any workload.

The filtered events show the Application warning and three Pod warnings linked to `iss-25`. Counts include subsequent pull retries. The chat pane identifies the missing tag.

![Alwayson links demo-web warnings to iss-25 and reports nginx:no-such-tag](screenshots/alwayson-events.jpg)

**How to follow this run** — In Temporal's default namespace, select All and refresh. Compare each timeline with `temporal workflow show --workflow-id <id> -o json` in the Temporal Pod.

- Parent `rca-auto-default-deployment-demo-web`, Run ID `01a280c4-0c69-779e-b942-ef53fa61483a`, queue `alwayson-leader`. Event 5 scheduled Spawn, 15 OpenRoom, 25 Ask, 31 initiated the child, 33 confirmed its start and 80 recorded its completion. Events 103 and 109 scheduled Remember and Remove. Event 115 completed the investigation.
- Child `ao-rca-53fa61483a-1`, Run ID `01a280c4-21d4-72a4-9d1f-de4c1a7a8d7d`, queue `ao-rca-53fa61483a`. Four Gemini `gemini-3.1-flash-lite` model activities completed at events 36, 76, 116 and 150. Kubernetes MCP `pods_list_in_namespace` (40–42) found the affected Pod. `pods_get` (80–82) returned `nginx:no-such-tag` and `ErrImagePull`. Event 160 completed the child.

![Completed Temporal RCAWorkflow with 115 events and the handoff to SpotWorkflow](screenshots/temporal-rca.jpg)

In AX Studio, the Task name and agent queue both match the child's queue. Studio shows the final state. Use Temporal history for execution times.

![AX Studio shows suspended Task ao-rca-53fa61483a and the matching queue on kind-lab5-temporal](screenshots/ax-spot.jpg)

## Recovery and replay

December 16, 2026 · UTC · `kind-lab5-temporal` · `default/demo-web` · leader `alwayson/alwayson-67bdbdc4b6-pmnlg`. The Mac used the dedicated Lab 5 kubeconfig and explicit context for the [course demo commands](../Makefile#L72-L79).

### Automatic closure of iss-25

At 21:50:37 I ran `kubectl --context kind-lab5-temporal -n default set image deployment/demo-web nginx=nginx:1.27`. Pod `demo-web-6bb474db4d-fp4ll` became Ready and the Deployment reached 1/1. The Application transitioned to Ready at 21:50:50. The leader recorded the following fields in one log entry.

```json
{"time":"2026-12-16T21:50:50Z","application":"default/demo-web","ready":"True","reason":"ComponentsReady","closed":["iss-25"],"message":"application state"}
```

`GET /api/issues?service=demo-web&status=closed` confirmed the original `first_seen` of 21:30:27 and `closed_at` of 21:50:50. No one manually closed the issue. The demo resources still existed when it closed.

![Alwayson shows iss-25 closed at 21:50:50 UTC](screenshots/recovery-iss-25.jpg)

### New failure and detection

At 21:51:37 I deleted only the Deployment and Application in [demo-web.yaml](../alwayson/demo/demo-web.yaml), waited for the healthy Pod to disappear and reapplied that manifest at 21:51:38. The new Application reported `ComponentsNotReady` (0/1).

| UTC | Observation |
|---|---|
| 21:51:39–40 | `kubectl get events` for Pod UID `3092ff53-9f1c-44ef-a09d-ef0b02738ebc` and the leader informer both showed `demo-web-6768749f44-fxmjj.18f1da6fb1451fc0`. The missing tag led to `ErrImagePull` and `ImagePullBackOff`. |
| 21:51:41–46 | Alwayson opened `iss-26`, grouped all three warnings and kept severity `critical` (`changed=false`). The original issue remained closed. |

![New iss-26 with three Pod warnings next to closed iss-25, before the second prompt](screenshots/replay-iss-26.jpg)

### One chat request, one new investigation

I sent this once in Alwayson chat.

> Start one new RCA for demo-web in namespace default (issue iss-26) using start_rca. Delegate to a spot, return the workflow ID and first hypothesis. Do not start a watch or change any workload.

Temporal reused Workflow ID `rca-auto-default-deployment-demo-web`. The **Run ID** distinguishes this investigation from the original. I checked both histories with `temporal workflow show --workflow-id <id> --run-id <run> -o json` in the Temporal Pod.

| Execution | Run ID | Start → completion UTC | Task queue |
|---|---|---|---|
| Parent RCA | `01a280d7-5eda-73c9-928c-aca858e20b0c` | 21:52:07.898 → 21:52:43.040 | `alwayson-leader` |
| Child `ao-rca-a858e20b0c-1` | `01a280d7-65db-71db-823f-3e7c36e4ea94` | 21:52:09.691 → 21:52:42.072 | `ao-rca-a858e20b0c` |

| Temporal shows the two active executions | AX Studio shows the matching Task running |
|---|---|
| ![Running parent and child with new Run IDs above the earlier completed run](screenshots/replay-temporal-running.jpg) | ![AX Task ao-rca-a858e20b0c running while the original Task is suspended](screenshots/replay-ax-running.jpg) |

Parent event 33 identified the child Run ID. Child events 40–42 (`pods_list_in_namespace`) found the new Pod. Events 80–82 (`pods_get`) returned `demo-web-6768749f44-fxmjj`, `nginx:no-such-tag` and `ErrImagePull`. Parent event 80 recorded child completion and 115 completed the RCA.

AX Studio and `ax --context kind-lab5-temporal -a default get tasks` then showed `ao-rca-a858e20b0c` Suspended. The RCA API returned `done`, seven steps and the same agent name. At 21:53:17 the Application was still 0/1 and `iss-26` remained open.

![Alwayson chat shows the iss-26 request and missing-tag diagnosis while the issue is open](screenshots/replay-rca-result.jpg)

### Final recovery

At 21:53:38 I repeated the image fix. At 21:53:39 the leader logged `ComponentsReady`, `ready=True` and `closed=["iss-26"]`. At 21:53:57 the Deployment and Application were both 1/1. Pod `demo-web-6bb474db4d-t284k` was Ready on `nginx:1.27` with the same digest as the first repair, `sha256:6784fb0834aa7dbbe12e3d7471e69c290df3e6ba810dc38b34ae33d3c1c05f7d`.

`GET /api/issues?service=demo-web&status=open` returned zero. The closed filter returned both IDs. The summary banner in the screenshots reflects an earlier cluster-wide assessment. Use the filtered rows and `closed_at` for this service.

![Both demo-web issues closed, with iss-26 closed at 21:53:39 UTC](screenshots/replay-recovered.jpg)

## MAX · status in 5 minutes

December 16, 2026 · UTC · `kind-lab5-temporal` · [Implementation and Lab 4 comparison](max.md)

I ran `go test -mod=readonly ./... -count=1` in the Lab 5 agent checkout. All 21 packages with tests passed. Temporal's virtual clock covered the deadline and cancellation. The [ARM64 build](build-max.sh) and [registry helper](serve-arm64.sh) staged manifest `sha256:d9f16da8de0d318fd485ab3e167cc92c8f5055c341d227996cf475db0614b2a5` on both workers. OpenTofu updated only `kubectl_manifest.rset`. Flux reported `alwayson.v2` Ready and Pod `alwayson-8497d97967-z89g4` started the leader.

I sent **status in 5 minutes** once through `POST /api/chat`. The stream emitted `schedule_status` with `delay_minutes=5`. The response and `GET /api/chat/history` agreed on the following execution.

- Workflow ID `status-ICUXLHB2UITHOBWO3K4MWCIN24`
- Run ID `01a280e1-fbe5-73fb-9f40-a71c22afff4a`
- Temporal namespace `default`, queue `alwayson-leader`, target `default/Deployment/demo-web`

![Running StatusWorkflow with target, request time and deadline in the Temporal input](screenshots/max-status-booked.jpg)

| UTC | Caller and observation |
|---|---|
| 22:03:43.458607854 | Leader recorded the request with deadline 22:08:43.458607854. The Deployment was 1/1. |
| 22:03:43.478 | Temporal event 5 started the remaining 299.989 s wait. |
| 22:04:36–48 | I scaled only `demo-web` from 1 to 2 with `kubectl scale`. Both replicas were ready and updated at generation 3. History still ended at event 5. |
| 22:08:43.469729412 | Event 6 fired the timer 11 ms after the deadline. |
| 22:08:43.486–43.501 | Events 10–12 ran `Check`. Kubernetes returned `Deployment/demo-web: 2 of 2 ready, 2 up to date`. A separate `kubectl get deployment demo-web -o json` confirmed 2/2 at generation 3. |
| 22:08:43.590929844 | After `OpenRoom`, event 24 completed `Post` about 132 ms after the deadline. The UI received one result without a follow-up prompt. |
| 22:08:44.652 | Event 30 completed `Remember` and 34 completed the workflow. The Temporal result matched the Matrix-backed chat history. |
| 22:08:52–22:09:18 | I restored one replica. The Deployment and Application returned to 1/1. Both course loops remained Running. |

![Completed Temporal timeline showing Sleep, Check, OpenRoom, Post and Remember](screenshots/max-status-timeline.jpg)

![The original chat request, booking receipt and automatic 2/2 status response](screenshots/max-status-result.jpg)

The report used the **two replicas present at the deadline**. Repeating the original observation would have returned one. The leader handled the read directly without spawning an AX Task.

I compared `temporal workflow show` and `temporal workflow result` with the IDs above in the Temporal Pod. A temporary Go SDK replay test passed against both the waiting history (5 events) and completed history (34 events). `go vet ./internal/durable ./internal/chat` passed.
