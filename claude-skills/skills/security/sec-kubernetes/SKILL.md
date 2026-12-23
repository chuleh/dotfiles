---
name: sec-kubernetes
description: Kubernetes security hardening guidance — Pod Security Standards, SecurityContext, RBAC, secrets management, and resource limits. Use when creating or editing Kubernetes manifests, Helm charts, kustomize overlays, Pod/Deployment/StatefulSet specs, ServiceAccounts, Roles/RoleBindings, or any k8s YAML.
---

# Kubernetes Security

## Pod Security Standards
- **Always use Pod Security Standards (restricted profile preferred)**
- **Always define SecurityContext on every container, including init containers** (`allowPrivilegeEscalation`, `capabilities`, and `readOnlyRootFilesystem` are not valid at pod level):
  ```yaml
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
    allowPrivilegeEscalation: false
    capabilities:
      drop:
        - ALL
    readOnlyRootFilesystem: true
    seccompProfile:
      type: RuntimeDefault
  ```
  - If this is not defined in the current yaml file working on let the user know
  - Prompt the user to enable securityContext. If it's kept disabled, ACK and move on
- Never set `privileged: true`, `hostNetwork`, `hostPID`, `hostIPC`, or mount `hostPath` without explicit justification
- Enforce the restricted profile with namespace labels:
  ```yaml
  metadata:
    labels:
      pod-security.kubernetes.io/enforce: restricted
      pod-security.kubernetes.io/warn: restricted
  ```

## Images
- Pin by digest (`image: registry/app@sha256:...`) or a specific tag; never `latest`

## Network
- Give every namespace a default-deny NetworkPolicy, then allow only the traffic needed, including DNS egress:
  ```yaml
  apiVersion: networking.k8s.io/v1
  kind: NetworkPolicy
  metadata:
    name: default-deny
  spec:
    podSelector: {}
    policyTypes: ["Ingress", "Egress"]
  ```
- NetworkPolicy has no effect unless the cluster's CNI enforces it

## Resource Management
- **Always set resource limits and requests:**
  ```yaml
  resources:
    requests:
      memory: "128Mi"
      cpu: "100m"
    limits:
      memory: "512Mi"
      cpu: "500m"
  ```

## RBAC Best Practices
- Use specific Role bindings, not ClusterRoles unless necessary
- Never use `*` for resources or verbs - be explicit unless requested by the user to use `*`
- Regularly audit ServiceAccount permissions
- Prefer separate ServiceAccounts per workload
- Set `automountServiceAccountToken: false` unless the pod calls the Kubernetes API

## Secrets Management
- Never put secret values in pod specs, ConfigMaps, or committed `Secret` manifests; reference a Secret by name, preferably mounted as a read-only file
- Use External Secrets Operator or similar for secret injection
- Enable encryption at rest for etcd
