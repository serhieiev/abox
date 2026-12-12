# Lab 3 assignment status

| Assignment item | Status | What verified |
|---|---|---|
| 1. Deploy Abox in Codespaces or on your own infrastructure | Deployed · one release open | Abox from `kagent-1.0` runs on the dedicated local Podman-backed kind cluster `lab3-memory`. All three nodes reported Ready. X-Ray, kagent and Substrate are ready. Full Flux reconciliation is still open because the registry cannot find the `ego:0.8.3` chart. |
| 2. Configure X-Ray multi-tenant authentication | Verified | The tenant and agent records exist for `lab3-memory` and `lab3-agent`. The agent credential listed 12 tools at `/mcp/t/lab3-memory`. An anonymous request to the same endpoint returned HTTP 401. |
| 3. Connect an agent to remote memory | Verified | The in-cluster Abox `alwayson` Deployment uses the tenant MCP endpoint and the `mem.lab3-memory` map. Its Pod successfully read a known X-Ray record through the cluster Service. |
| 4. Exercise remember, analyze and forget | Verified | For INC-482, the agent saved the handoff and follow-up, recalled the rollback and identified the database pool check as the next action. After the pool was ruled out, a direct X-Ray read confirmed the reminder was gone and the timeline remained. Gemini hit its daily quota after the memory updates. |

[Lab evidence and verification logs](evidence.md)
