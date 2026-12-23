---
description: Spawn the cloud-security-k8s agent to review container/K8s changes
---
Use the cloud-security-k8s subagent to review $ARGUMENTS for container,
Docker, and Kubernetes security issues. Delegate to that agent; do not do
the review yourself.
If no target is given above, review the current branch's diff against main,
including uncommitted changes.
