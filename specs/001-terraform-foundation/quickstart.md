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
4. The owner identified `terraformsaeheus2` as the sole Terraform state account; read-only
   container discovery found only `tf-state-container`. Five state documents were checked
   for exact pilot IDs, but the strict ownership review remains incomplete because some
   managed instances have non-ARM or opaque identities. Resolve those instances and recheck
   that the chosen key is unused. Do not modify existing state during discovery.
5. The user confirmed ownership of the subscription's resources. Review the dashboard
   pilot's dependencies and group contents, and
   select one low-risk shared-resource pilot subject to the same ownership and state checks.
   Approve a separate isolated disposable test scope. Treat the subscription as production.
   A read-only ARM query returned inherited management-group and subscription policy
   assignments for the pilot; their effective implications still require review.
6. Review the draft dashboard root and direct-AzAPI fallback in `plan.md`. Retain its
   private template in approved protected storage and provide it only to trusted pipeline
   jobs. If evaluating Azure Export for Terraform, use HCL-only mode in a new empty private
   directory; do not export into, append to, or modify existing state.

The current session's protected files include a reconciled map and dashboard pilot review
(`foundation-reconciliation-full-20261229-221827.json` and
`dashboard-pilot-review-20261229-221916.json`). Retain reviewed evidence in approved
protected storage before relying on it beyond this session. Unresolved entries, inherited
controls, opaque state identities and proposed keys remain review gates, not approvals.

The pause-app source and legacy deployment path were reviewed read-only; see the session's
protected `fabric-pause-baseline-review-20261230.json`. The source still references its
former workspace. A read-only check found the component in the configured existing state;
accountable ownership, exclusivity and external deployment controls remain unverified.
Keep affected deployment blocked, and retain the evidence in approved
protected storage before relying on it beyond this session.

A read-only service-connection review found that `fabric-sc` uses workload identity
federation for the selected subscription. Its identity has an unconditional Storage
Blob Data Contributor assignment at the existing state account and subscription-scoped
Contributor and Role Based Access Control Administrator assignments. These assignments
do not prove effective data-plane access, absence of denies, or authorization for a new
pipeline; verify those from the protected job before any backend operation. No assignment
or service-connection authorization was changed.

## Implementation Acceptance (Later, Not Performed by Planning)

1. Connect the GitHub repository to the selected Azure DevOps `Fabric` project and protect identities, environments,
   pipeline definitions, reviewers and artifacts. Implement the contract and run
   non-deploying validation before enabling deployment.
2. Verify a PR generates a restricted plan and rendering. Approving a plan authorizes only
   that exact plan and environment. Exercise mismatch, changed revision, stale state,
   protected-resource deletion, missing approval and an unmerged PR; each must block
   execution. Verify the approved PR merged to the required branch and its promoted tree
   matches before CD applies the same plan, without another approval for that plan.
3. After the ownership/key gates pass, configure the trusted Azure DevOps identity with
   resource read and state-container write/lease access, applying the scoped `fabric-sc`
   exception in constitution principle VII where used, and supply the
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
   Use isolated preview state, protect inputs and outputs, and never deploy a preview artifact.
6. Locate and review the affected Fabric pause-app Terraform and legacy deployment path.
   Block deployment of the affected stack through this foundation until its source is
   reconciled with Fabric-LAW; record external deployment paths that remain outside this
   pipeline's control. Do not modify the existing state or Azure during reconciliation.

## Recovery and Recreation Review

- Record the approved stack revision, provider lock file, Terraform version, module
  versions, target subscription and state key. The existing backend is a shared
  dependency, not part of a workload. Document who can recover its state and a
  protected, tested recovery procedure; never overwrite another state or assume that
  recreating resources also recovers their data.
- Inventory protected inputs and their approved storage, authorized readers, versions
  and recovery owners without putting contents in Git or public artifacts. For the
  dashboard, this includes the private template; its external Data Factory reference
  must remain available and must not become workload-owned through recreation.
- Identify workload data, backup and restore responsibilities, external references,
  identities, access, DNS/network dependencies and recovery order before choosing a
  recreation exercise. A configuration preview cannot verify data restoration,
  availability, permissions or downstream behavior.
- Where a safe provider and inputs are available, preview creation only in a trusted,
  isolated temporary configuration with a local empty state and import blocks removed
  only from that copy. Never access existing state or apply the preview, and restrict
  its inputs, logs and outputs. A preview is not an approved deployable plan; if this
  isolation cannot be established, report that the preview is unavailable. The dashboard
  mock-provider test exercises such a creation preview with synthetic inputs, not the
  private template or live Azure; it does not replace the general preview workflow.
- `Get-RecreationPreview` currently supports only the exact reviewed dashboard source
  and provider lock, using a local backend, mock AzAPI and synthetic input. It reports
  unavailable for changed or unsupported configurations, retains no deployable plan,
  and does not establish recovery or integrate with the pipeline.
- A suitable representative real test is a newly created test-only resource group and
  empty storage account using independently approved names, ownership, access and an
  unused state key. It contains no production data or shared resources. Review create,
  destroy, recreate and cleanup plans separately, with actual group contents and
  dependencies checked before deletion and protected resources and unrelated states
  compared throughout. Until scope, key, pipeline and each plan are approved, use
  synthetic fixtures and do not delete or change existing resources.
