# Contract: Azure DevOps Plan Review and Deployment

## Inputs and Outputs

- Before either existing-resource pilot is planned, review an isolated HCL-only
  `aztfexport` output or a documented alternative for each selected resource. Verify the
  mapping, skipped resources, dependencies and sensitive values; prepare explicit import
  blocks only for the approved scope. Prefer AzureRM and justify other provider choices.
  The export does not write the target state or authorize any import.
- An eligible infrastructure PR identifies the exact revision, stack, state identity and
  target environment. Feature PRs may target production; feature and release PRs identify
  their target. The current subscription is production. The connection is configured later.
- The trusted plan job emits a saved plan, readable rendering, freshness baseline and
  metadata tying their digests to the run, PR revision/tree, stack, state and environment. Plan artifacts,
  renderings, execution context and logs are access-controlled and kept out of Git.
- A stack requiring private inputs receives them only in trusted jobs from approved
  protected storage. Bind the input identity or digest to the review record without
  exposing its contents; provide the compatible input and execution context for apply.
- The authorized reviewer sees the rendering and metadata, and approves that exact plan
  and baseline for that environment. Approval also authorizes its deployment, not a
  different plan, baseline or environment. The approval record must include an authenticated
  reviewer decision binding the run, plan digest and baseline digest; verify the approval's
  association with that run independently. A native approval status alone is insufficient.

## Required Checks

- Untrusted PR code has no access to secrets, private inputs or deployment-capable
  credentials. Protected pipeline definitions and service connections restrict planning
  access to explicitly trusted revisions and code; branch names alone do not confer trust.
  Before planning, authenticate GitHub review evidence and require an authorized code
  review of the exact PR revision. A changed revision requires a new code review. This
  code review is separate from the subsequent approval of the generated plan.
- Apply runs only in Azure DevOps and downloads the exact approved run's artifact, never
  an unqualified latest artifact. It verifies the plan digest, approved identity, target
  and promoted revision/tree before execution.
- New PR changes, changed merge content, stale state, artifact mismatch or detected drift
  stop deployment and require a new plan and approval. A plan must not be silently
  regenerated. Before apply, run a read-only refresh/comparison for relevant resources
  against the approved plan's baseline; block if checks fail, detect drift or cannot
  establish required freshness. This cannot eliminate changes after the check. Configure
  a protected Azure DevOps exclusive lock with sequential behavior per state, hold it across
  preflight, apply and post-import verification, and also use Terraform backend locking.
  The Azure DevOps lock does not serialize external writers.
- A workload destroy plan containing shared, protected, unresolved or foreign-owned
  resources fails closed. Before deleting a resource group, enumerate its actual contents
  and dependencies and block deletion if any are unclassified, foreign-owned, protected,
  or outside the approved teardown scope; group deletion can cascade beyond the plan.
  Invoke these checks in the deployment path, with group enumeration immediately before
  deletion. Pilot imports require ownership verification and an approved import-only plan.
  Before its apply, persist a protected pending import record. Automatically record a
  subsequent no-change verification for each import event and block later applies until all
  events for that stack are verified, including when a run is interrupted.
  This verification does not require another approval for the same import plan.
- Prefer native Azure DevOps checks, artifacts, permissions and approvals where they meet
  the contract. Before enabling apply, demonstrate that the chosen event store has protected
  retention, complete history, deletion detection and recoverable verification records;
  pipeline artifacts alone are not assumed to establish these properties. Use a minimal
  additional verifier or protected ledger only where native controls cannot meet the gate.
- The plan/apply execution context must be compatible, including Terraform version,
  providers, platform, paths as needed, and intended Azure identity and subscription.

## Failure Behavior

Missing access, absent or unbound approval, failed checks, unverified ownership, incomplete
export coverage, missing ledger history, or a collision with existing state blocks the
affected operation. No fallback may create a new backend, use account keys to bypass denied
data-plane access, or deploy a different plan.
