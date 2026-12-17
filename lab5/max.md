# MAX · status in 5 minutes

Send **status in 5 minutes** in Alwayson chat. The receipt gives the target, Workflow ID, Run ID and UTC deadline. In Temporal, open the default namespace and search for that Workflow ID. Event 5 in the [verified run](evidence.md#max--status-in-5-minutes) starts the timer. The result arrives in the same chat without a second prompt.

| Responsibility | Lab 4 | Lab 5 |
|---|---|---|
| Accept work | AX actor schedules a cluster report | Alwayson leader starts a one-shot `StatusWorkflow` on `alwayson-leader` |
| Wait | Go workqueue requeues a persisted ConfigMap entry | Temporal stores the deadline and fires a durable timer. A late worker uses the original deadline. |
| Read | Actor samples cluster counts | Leader runs a fresh read-only Kubernetes Deployment check at or after the deadline |
| Deliver | User requests the report by ID from its owning actor | Matrix posts the result to Alwayson chat. Temporal retains it in workflow history. X-Ray receives a best-effort copy. |

## How it works

The [Lab 5 agent](https://github.com/serhieiev/alwayson/tree/47a92700c125f5ec33721eb3fa52d31342ec3a6b) is based on [945b8b66](https://github.com/triageagent-dev/alwayson/tree/945b8b66fd3ea38a84c0c3aab9d36df320962d36).

1. [`internal/chat/chat.go`](https://github.com/serhieiev/alwayson/blob/47a92700c125f5ec33721eb3fa52d31342ec3a6b/internal/chat/chat.go) routes the exact command to `schedule_status` without a model round trip. Other wording can use the tool through Gemini. Each new submission starts a separate run.
2. [`internal/durable/tools.go`](https://github.com/serhieiev/alwayson/blob/47a92700c125f5ec33721eb3fa52d31342ec3a6b/internal/durable/tools.go) exposes the tool. [`status.go`](https://github.com/serhieiev/alwayson/blob/47a92700c125f5ec33721eb3fa52d31342ec3a6b/internal/durable/status.go) accepts 1–1440 whole minutes and an optional namespace and Deployment name. The default is `default/Deployment/demo-web`. This lab uses a shared Matrix room.
3. [`leader.go`](https://github.com/serhieiev/alwayson/blob/47a92700c125f5ec33721eb3fa52d31342ec3a6b/internal/durable/leader.go) registers the workflow. The timer waits for the remaining interval, then `Check` reads the live Deployment. The report includes ready and updated counts. Missing or inaccessible resources give an unknown result.
4. `OpenRoom` and `Post` deliver the result. A retried post uses the same Matrix transaction ID. Failed delivery fails the workflow. The existing `Remember` activity runs after delivery. No AX spot is needed for this read.

[Chat tests](https://github.com/serhieiev/alwayson/blob/47a92700c125f5ec33721eb3fa52d31342ec3a6b/internal/chat/status_test.go) cover the direct command and model tool route. [Workflow tests](https://github.com/serhieiev/alwayson/blob/47a92700c125f5ec33721eb3fa52d31342ec3a6b/internal/durable/status_test.go) cover the timer, cancellation, invalid inputs, late execution and failed delivery.

## Rebuild on the existing Lab 5 cluster

Use sibling `lab5/alwayson` and `lab5/abox` checkouts with the course base image and registry from [bootstrap](bootstrap-review.md). Run from the Abox root.

```bash
export KUBECONFIG="$HOME/.kube/abox/kind-lab5-temporal"
(cd ../alwayson && go test -mod=readonly ./... -count=1)
bash lab5/build-max.sh
claim=$(kubectl --context kind-lab5-temporal -n alwayson get pvc lab5-arm64-registry -o jsonpath='{.metadata.uid}')
bash lab5/serve-arm64.sh --max "$claim"
```

Use the **manifest digest** from the final registry reference for `lab5_status_digest` in the local, ignored `bootstrap/lab5-status.auto.tfvars`. Keep the same Lab 5 inputs as [the original plan](plan.sh). Review the in-place ResourceSet change before applying. Flux updates the leader and the template for future AX spots. The leader uses Recreate, so its in-memory issue list resets. To revert, set the digest override to an empty string and reconcile after pending status runs finish.
