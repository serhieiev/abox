# Lab 4 assignment status

**GitHub** · [Abox deployment and evidence](https://github.com/serhieiev/abox/tree/codex/lab4-ax-studio) · [Alwayson agent and tests](https://github.com/serhieiev/alwayson/tree/codex/lab4-max)

| Assignment item | Status | What verified |
|---|---|---|
| 1. Deploy Abox and fix X-Ray, Kubernetes MCP and GitHub MCP access | Verified | [Abox deployed on three Ready nodes](evidence.md#2026-12-1314--abox-deployment). The [standalone Pod](https://github.com/serhieiev/abox/blob/f6b2a8eb8a07f12e9107f555854cf222dd6d5f34/alwayson/chart/templates/deployment.yaml#L46-L66) and [AX Task](https://github.com/serhieiev/abox/blob/f6b2a8eb8a07f12e9107f555854cf222dd6d5f34/alwayson/chart/templates/task.yaml#L107-L114) each [read an X-Ray prompt](evidence.md#2026-12-1314--x-ray-tenant-access), [matched a Pod UID against kubectl and read a pinned GitHub file](evidence.md#2026-12-14--kubernetes-and-github-mcp). [Agent file reads](https://github.com/serhieiev/alwayson/blob/a96541cd090662f4c726d6ddc1adf9277a2d2d2b/internal/mcp/server/gateway.go#L153-L163) were limited to `serhieiev/abox`. The `ego` chart was unavailable. |
| 2. Explore AX and AX Studio | Verified | Started Studio with the [course launcher](https://github.com/serhieiev/abox/blob/f6b2a8eb8a07f12e9107f555854cf222dd6d5f34/scripts/ax.sh). [Studio and CLI comparison](evidence.md#2026-12-14--ax-and-ax-studio) confirmed the same running `default/alwayson` Task, session, actor UID and image. |
| 3. Run a sample sandbox and trace the AX controllers | Verified | Followed the [course Task](https://github.com/serhieiev/abox/blob/f6b2a8eb8a07f12e9107f555854cf222dd6d5f34/alwayson/chart/templates/task.yaml#L87-L133) through actor creation, resume, workspace readiness and Event cache sync. The [controller timeline](evidence.md#2026-12-14--sample-sandbox-and-controllers) shows how AX and Substrate used an existing worker. |

## MAX

**Verified.** The [chat tools](https://github.com/serhieiev/alwayson/blob/a96541cd090662f4c726d6ddc1adf9277a2d2d2b/internal/chat/max.go) passed **cluster report in 5 min** to the [scheduler](https://github.com/serhieiev/alwayson/blob/a96541cd090662f4c726d6ddc1adf9277a2d2d2b/internal/max/controller.go). It recorded the [AX actor identity](https://github.com/serhieiev/alwayson/blob/a96541cd090662f4c726d6ddc1adf9277a2d2d2b/internal/max/identity.go) and ran the report on the first attempt. I retrieved the report by work ID in chat. [Request, deadline and execution time](evidence.md#2026-12-14--max-scheduled-report)

[Lab evidence and verification logs](evidence.md)
