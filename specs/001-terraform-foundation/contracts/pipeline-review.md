# Contract: Azure DevOps Plan Review and Deployment

## Inputs and Outputs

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
  different plan, baseline or environment.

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
  establish required freshness. This cannot eliminate changes after the check. Lock and
  serialize operations by state.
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
- The plan/apply execution context must be compatible, including Terraform version,
  providers, platform, paths as needed, and intended Azure identity and subscription.

## Failure Behavior

Missing access, absent approval, failed checks, unverified ownership, or a collision with
existing state blocks the affected operation. No fallback may create a new backend, use
account keys to bypass denied data-plane access, or deploy a different plan.
