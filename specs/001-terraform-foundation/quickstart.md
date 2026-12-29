# Validation Guide: Terraform Foundation

## Planning Review Now

1. Review `plan.md`, `research.md`, `data-model.md`, and `contracts/pipeline-review.md`.
   These are design artifacts, not infrastructure deployments or Terraform plans.
2. Use the owner-decided `resource-stack-proposal-by-resource-group-20261229.csv` and
   review the dependency export in the private session files directory. Confirm
   sensitive detail is not committed to this public repository.
3. Inspect relevant child/provider-managed resources,
   inherited policy, locks, identities and dependencies, and record unresolved entries.
   Validate actual resource ownership rather than assuming resource-group boundaries.
4. Blob listing now works; five existing state documents in the specified container were
   checked for exact pilot resource IDs. Review other known state locations and recheck
   that the chosen key is unused. Do not modify existing state during discovery.
5. Review the selected dashboard pilot's owner, dependencies and group contents, and
   select one low-risk shared-resource pilot subject to the same ownership and state checks.
   Approve a separate isolated disposable test scope. Treat the subscription as production.
6. Review the draft dashboard root and direct-AzAPI fallback in `plan.md`. Retain its
   private template in approved protected storage and provide it only to trusted pipeline
   jobs. If evaluating Azure Export for Terraform, use HCL-only mode in a new empty private
   directory; do not export into, append to, or modify existing state.

## Implementation Acceptance (Later, Not Performed by Planning)

1. Connect the GitHub repository to Azure DevOps and protect identities, environments,
   pipeline definitions, reviewers and artifacts. Implement the contract and run
   non-deploying validation before enabling deployment.
2. Verify a PR generates a restricted plan and rendering. Approving a plan authorizes only
   that exact plan and environment. Exercise mismatch, changed revision, stale state,
   protected-resource deletion and missing approval; each must block execution.
3. After the ownership/key gates pass, configure the trusted Azure DevOps identity with
   least-privilege resource read and state-container write/lease access, and supply the
   protected dashboard template. Review a plan for the two imports with zero Azure resource
   creates, updates or deletes. Apply that exact approved plan into a new isolated state,
   without modifying any pre-existing state; automatically record a post-import no-change
   plan before any subsequent apply. The earlier local test does not satisfy this check.
   Select and adopt the shared pilot through its own approved import-only plan and new shared
   key, with the same automatic post-import verification and without changing Azure resources.
4. Through the approved pipeline only, create, destroy and recreate the approved isolated
   disposable test workload. Review each plan and verify shared resources and the backend
   remain unchanged throughout. Do not execute a teardown containing protected or
   unresolved resources. Before deleting its resource group, verify its actual contents
   and dependencies, including resources absent from state, are all in the approved scope.
5. Use non-destructive recreation previews where feasible and real isolated representative
   tests when suitable and separately approved. Identify protected inputs, state recovery,
   external dependencies and workload data; a no-change plan alone does not prove recovery.
