# Lab 5 · Temporal

[Course demo](https://github.com/den-vasyliev/abox/tree/f3f1b575691de4d167172928ace295c81c315dd8) · [Alwayson implementation](https://github.com/serhieiev/alwayson/tree/47a92700c125f5ec33721eb3fa52d31342ec3a6b) · [Lab evidence and verification logs](evidence.md)

| Assignment item | Status | What verified |
|---|---|---|
| 1. Reproduce the lecture demo | Verified | [Alwayson detected the missing image](evidence.md#2026-12-16--demo-web-incident-and-root-cause-analysis). Temporal delegated the investigation to an AX spot. [Both runs](evidence.md#recovery-and-replay) identified `nginx:no-such-tag`. Application recovery automatically closed `iss-25` and `iss-26`. |
| 2. MAX · Implement “status in 5 minutes” | Verified | The [workflow](https://github.com/serhieiev/alwayson/blob/47a92700c125f5ec33721eb3fa52d31342ec3a6b/internal/durable/status.go) waited five minutes and read Kubernetes. [Chat received 2/2 ready](evidence.md#max--status-in-5-minutes) after I changed the replica count from 1 to 2 during the wait. [Implementation and tests](max.md) |
| 3. Choose workflows for SRE work | Complete | Completed separately. |
