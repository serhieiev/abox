# Lab 4 assignment status

| Assignment item | Status | What verified |
|---|---|---|
| 1. Deploy Abox and fix X-Ray, Kubernetes MCP and GitHub MCP access | Verified | On `kind-lab4-ax`, both the standalone Pod and the AX Task read their tenant’s reflection prompt, returned a Pod UID matching kubectl and read a pinned file from `serhieiev/abox`. The separate `ego` chart remained unavailable. |
| 2. Explore AX and AX Studio | Verified | Studio and the host CLI showed the same running `default/alwayson` Task, session, actor UID and image. |
| 3. Run a sample sandbox and trace the AX controllers | Verified | Traced the course `alwayson` sandbox from actor creation through resume, workspace readiness and Event cache sync on an existing Substrate worker. |

## MAX

**Verified.** The [Alwayson scheduler](https://github.com/serhieiev/alwayson/tree/a96541cd090662f4c726d6ddc1adf9277a2d2d2b/internal/max) bound **cluster report in 5 min** to the AX Task and actor. The report ran on the first attempt. I retrieved the result by work ID in chat.

[Lab evidence and verification logs](evidence.md)
