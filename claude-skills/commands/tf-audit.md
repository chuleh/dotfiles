---
description: Spawn the terraform-security agent to review Terraform changes
---
Use the terraform-security subagent to review $ARGUMENTS for Terraform and
infrastructure security issues. Delegate to that agent; do not do the
review yourself.
If no target is given above, review the current branch's diff against main,
including uncommitted changes.
