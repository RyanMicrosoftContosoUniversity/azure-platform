# Azure DevOps connection and trust requirements

## 2026-12-31 validation status

Local formatting, backend-free Terraform validation, repository content scanning and
targeted Pester suites passed. The protected plan and deploy definitions remain disabled
because maintainer review, protected resource checks, effective identity access,
per-state locking, freshness collection and durable import history remain unverified.

Azure DevOps setup inventory and partial protection work completed on 2026-12-31:

- The `Fabric` project is `5fa2c482-b68c-477d-bfdb-15c5a02d8b43`.
- Pipeline 38, `azure-platform-terraform-validation`, is disabled.
- Pipeline 39, `azure-platform-terraform-plan`, is disabled.
- Pipeline 41, `azure-platform-terraform-deploy`, was created and disabled with automatic
  triggers removed.
- Pipeline 41 uses `pipelines/terraform-deploy.yml` and the feature branch.
- Environment 11, `terraform-foundation`, was created for protected Terraform approvals.
- The GitHub connection `0fcaa02c-cdd2-41eb-9798-eb9216cd2e8c` and
  `fabric-sc` workload identity connection `2604ee65-6d3a-4da7-b4eb-74f2312a6f49` exist.
- No Terraform trust-policy, scope-manifest or private-input secure files exist yet.
- The shared `fabric-sc` connection was not modified or restricted because existing
  consumers could be affected.
- The original `resource-groups/dashboards.tfstate` key was overwritten at the owner's
  request after copying the 181-byte empty state to
  `backups/resource-groups/dashboards-2026-12-31.tfstate`.
- Backup verification matched the original state byte-for-byte:
  SHA-256 `2fb9c4915578bddf0d59403e676243a6c83fe4bc9b8c952cb0deb6cba5c325c`.
- The original dashboard key was then deleted; it is absent. The dashboard resource and
  resource group were not changed.
- The `terraform-foundation-trust-policy.json`,
  `terraform-dashboard-scope.json`, and `terraform-dashboard-input.json`
  secure files exist in the `Fabric` project.
- The workflow-plan guard now rejects role assignments without an exact
  resource-group target.
- Backend key matching is case-sensitive.
- GitHub and dashboard source-response guards explicitly group numeric
  `int`/`long` type checks.
- Generated workload tags are HCL-escaped and aligned.
- Terraform validation reuses `pipelines/templates/install-terraform.yml`.
- The dashboard scope secure file intentionally has `scopeComplete`,
  `ownershipReviewComplete`, and `dependenciesComplete` set to false.
  Planning remains blocked until a protected scope review records complete evidence.
- GitHub revision review is authorized for `ryanMicrosoftTest`.
- Azure DevOps deployment approval is authorized for
  `admin@MngEnvMCAP372892.onmicrosoft.com`. The Entra identity and GitHub login are
  separate identities, and the secure trust policy uses the GitHub login.

## Workload lifecycle pipeline

`workload-lifecycle.yml` currently has **no approved workloads**. Initialization and planning
are hard-blocked until checks for reviewed, append-only ownership records in a separate
container and a per-state Azure DevOps environment lock are implemented and those controls
are configured and verified. Records must bind
the workload, exact state key, owner, approved resources and review digest. The environment
lock must span verification through initialization; Terraform's native backend lease is also
required for state operations. No state ownership checks are implemented in this path yet.
All applies are also blocked.
The lifecycle does not yet have a trusted approved baseline or a protected lock covering
fresh observation through apply. A new plan will be required after those are configured.
The baseline must cover the plan digest, state freshness and the exact in-scope resource IDs
and relevant properties; resource-group inventory and state-key checks remain separate gates.

1. `import`: plans adoption of existing resources. The plan must change nothing.
2. `destroy`: currently blocked. Group listings do not establish complete child and extension
   resource coverage or external dependencies, and no lock spans the final check and apply.
3. `create`: plans a rebuild from configuration. Data and site content are not restored.

The workload name is the folder under `stacks\resource-groups`, the resource group name and
the state key `resource-groups/<name>.tfstate`. A marker is an ownership and lifecycle
authorization, not an indication of importance. Before adding one, verify ownership,
dependencies, private inputs, state ownership, drift checks and recreation. Keep dashboard
and other production stacks gated until those requirements are proven; shared,
service-managed and critical observability resources must not be marked without that proof.
To add an approved workload, its folder needs:

- AzureRM resources, including the resource group
- `versions.tf` with a partial `azurerm` backend (no `key`), and `.terraform.lock.hcl`
- variables `subscription_id` and `import_existing`
- `imports.tf`, gated on `import_existing`
- `disposable.json` containing `{ "disposable": true }`
- its name in the `workload` parameter's `values` list in `workload-lifecycle.yml`

[my-first-static-web-app](../stacks/resource-groups/my-first-static-web-app/) is the example.
`scripts\new-workload-stack.ps1 -Name <group> -Location <region>` creates these files for a
resource group without a marker; add the group's other resources and complete the review
before adding a marker and replacing the `no-approved-workload` sentinel in `values`.

A recreated web app gets a new hostname. `containers-web-app-rg` runs on an App Service plan
in `az-web-app-rg`, which must exist first.

Groups are left out when recreating them from configuration would not give back what was
there: groups holding data or deployed code, Azure-managed groups, shared networking, the
state backend, groups with identity access that would be lost, and resources the provider
cannot describe (such as a Dev Center catalog with no access token).

The pipeline refuses AzAPI resources, resources outside the named group, virtual networks,
subnets, Bastion, DNS, policies, `Fabric-LAW` and the state storage account. It also refuses
resources whose IDs are not Azure Resource Manager IDs.
Create plans also reject resources whose group name is missing, unknown, or outside the
named group, including resource types that do not expose a `resource_group_name`.

It is separate from the foundation's protected plan and deploy pipelines described below.
It has no import ledger or protected-branch checks: anyone who can queue it and complete the
manual step can run it, and plan artifacts can contain secrets.

## Export-first control decisions

These are reuse or replacement decisions, not evidence that a control is wired or safe to
enable. Prefer protected Azure DevOps resources, approvals, artifacts and sequential locks
where they satisfy the contract. Keep existing code and its tests until an equivalent
replacement is verified; do not treat native approval status as a plan-digest binding.

| Control and existing helpers (`scripts\ci` unless noted) | Decision |
| --- | --- |
| `scripts\inventory\get-inventory.ps1`, `get-stack-map.ps1`, `get-dependencies.ps1`, `test-state-ownership.ps1` | Reuse for read-only discovery and fail-closed ownership review; gaps and opaque identities remain blockers. |
| `validate-terraform.ps1`, `test-repository-content.ps1`, `get-affected-stacks.ps1`, `test-provider-dependencies.ps1` | Reuse or adapt for reviewed locks and AzureRM-first exports; keep credential-free validation separate. |
| `assert-trusted-revision.ps1`, `test-trusted-revision.ps1`, `github-checkout-token.ps1`, `get-merged-revision.ps1`, `test-pilot-review-authorization.ps1` | Use protected Azure DevOps connection and permissions where applicable; adapt authenticated exact-revision and reviewer checks where native checks cannot establish them. Caller-supplied flags are not authenticated evidence. |
| `get-backend-key-listing.ps1`, `get-backend-state-fingerprint.ps1`, `test-backend-key.ps1`, `unrelated-backend-blobs.ps1` | Reuse and consolidate only after trusted read-only collection and complete location coverage are demonstrated; never modify pre-existing state. |
| `get-plan-freshness-observation.ps1`, `invoke-observed-plan.ps1`, `test-plan-freshness.ps1`, `read-approved-baseline.ps1` | Adapt or consolidate for the protected read-only baseline comparison; existing completeness flags do not prove scope. |
| `invoke-terraform-saved-plan.ps1`, `read-terraform-plan.ps1`, `write-plan-metadata.ps1`, `test-approved-plan.ps1` | Reuse or adapt the exact-plan, digest and rendering checks; native artifacts and approvals are candidates only when their authenticated run and digest bindings are proven. |
| `invoke-approved-deployment.ps1`, `invoke-workload-deployment.ps1`, `test-deployment-preflight.ps1` | Prefer native sequential per-state locking and protected environment controls; retain or consolidate predicates for uncovered checks. Existing injected callbacks are not a durable lock or ledger. |
| `test-import-only-plan.ps1`, `test-pilot-import-plan.ps1`, `test-shared-import-plan.ps1`, `test-post-import-plan.ps1`, `test-post-import-verification.ps1` | Reuse or adapt provider-neutral import and verification checks; a protected durable ledger and trusted automatic verification are still required. |
| `test-plan-ownership.ps1`, `test-group-deletion.ps1`, `get-resource-group-contents.ps1`, `get-shared-resource-observations.ps1`, `test-shared-infrastructure.ps1`, `test-fabric-telemetry-baseline.ps1` | Adapt for exported AzureRM resources and trusted current observations; keep fail-closed shared, dependency, telemetry and group-deletion gates. |
| `export-reviewed-dashboard.ps1`, `inspect-dashboard-providers.ps1`, `invoke-dashboard-pilot-plan.ps1`, `test-reviewed-dashboard-source.ps1`, `get-recreation-preview.ps1`, `get-reviewed-preview.ps1` | Replace or adapt dashboard-specific AzAPI assumptions after the HCL-only export is reviewed; retain old code and tests until equivalent export-first behavior is verified. |

The paired suites under `tests\ci` and `tests\inventory` remain regression coverage for
these controls. Revise them with each replacement and remove obsolete tests only alongside
verified replacement coverage. `terraform-validation.yml` remains the credential-free
draft; `terraform-plan.yml` remains deliberately stopped before Azure authentication.
Azure DevOps `Fabric` contains queue-disabled definitions `azure-platform-terraform-validation`
(ID 38) and `azure-platform-terraform-plan` (ID 39), both pointing to the feature branch.
They have no runs and the GitHub connection is not yet authorized for either definition.
Azure DevOps rejected non-running YAML previews while the queues were disabled, so their
server-side compilation remains unverified. `terraform-deploy.yml` is an unprovisioned,
evidence-only draft and is not authorized to deploy.

Read-only discovery found ready GitHub and `fabric-sc` service connections. The two
Terraform definitions described above remain disabled. The current GitHub identity has repository `READ` access;
its branch-protection lookup returned HTTP 404, which does not establish whether protection
exists. On 2026-12-30 the subscription owner reported reviewing the project rules. Their
maintainer authority and a durable review record have not been independently verified.
GitHub revision-review access and the required protected Azure DevOps resources also remain
unverified. These are blockers to the trusted path, not permissions to weaken or bypass it.

Read-only Azure DevOps inspection found `fabric-sc` authorized for all pipelines and no
checks configured on that connection. Consequently, a separate validation pipeline is
not isolated from this deployment-capable connection merely because its checked-in YAML
does not reference it. Restrict and verify connection access independently of PR-controlled
YAML before enabling untrusted PR validation. The connection is shared; do not change its
permissions or checks without authorization and assessing existing consumers. The owner
requires that existing pipelines using this connection remain unaffected and has ruled out
creating a separate project. Microsoft documents that open resources apply project-wide
and can instead be restricted to selected pipelines. Assess that option in the existing
project, including its effect on every current and future connection consumer, before
proposing any permission change. Until an effective boundary is verified, keep untrusted
PR validation disabled. Do not change the shared connection without authorization.

A read-only checks-configuration query found one approval check on the existing
`Fabric-Prod` environment and no checks on the existing `production` environment. Neither
showed an exclusive-lock check in that query. The query does not establish reviewer
authority, artifact-digest binding, resource permissions, a per-state lock or approval to
reuse either environment. Do not treat either environment as a completed deployment gate.

For the import ledger, the owner selected a new dedicated container in the existing
`terraformsaeheus2` account, separate from `tf-state-container`. This is a proposed record
store, not another Terraform state backend. The existing account has blob and container
soft delete, but those settings alone do not prove complete, tamper-resistant history.
Container-level immutable storage is a candidate: Microsoft documents support for
hierarchical-namespace accounts, but an unlocked policy does not provide delete
protection and records can be deleted after retention expires. The authorized retention
requirement is the lifetime of each managed stack. A container-level event-based hold is
one candidate for an unknown duration, but can be cleared by an authorized identity. A
time-based policy requires a verified renewal strategy and must not expire during the
stack's lifetime. Microsoft limits a locked container-level policy to five increases over
its lifetime, so an indefinitely repeating extension is not a valid renewal strategy.
Policy administration, independent deletion detection, writer permissions
and recovery remain to be designed and verified; in particular, `fabric-sc` has broad
existing permissions and must not be assumed unable to alter the store or its policy.
The container and policy require separate review. Before enabling any import or apply,
verify immutable append-only retention for the full managed-stack lifetime, independent
writer and administrator restrictions (`fabric-sc` must not administer the ledger),
independent deletion and version detection, and event logging. The implementation must
hold a lock covering the exact state key and its ledger record from durable pending
recording through durable no-change verification. Interrupted or failed verification
must leave a pending record that blocks subsequent applies.
`scripts\ci\test-import-ledger-chain.ps1` validates ordered pending and verified record
payloads against a supplied sequence-and-digest anchor, including interrupted events and
state-identity conflicts. It does not authenticate or retain that anchor, read Azure storage,
verify a no-change plan, or establish that history is complete. It is not wired into
deployment and cannot by itself authorize an apply.
Do not create the container or lock a policy as a substitute for those gates or a reviewed
deployment. See [Microsoft's immutable storage guidance](https://learn.microsoft.com/en-us/azure/storage/blobs/immutable-storage-overview).

The GitHub repository must be connected to the selected Azure DevOps `Fabric` project before the pipeline
can run. The repository and Azure DevOps owners must approve the connection, protected
pipeline definitions, trusted agent pool, artifact permissions, service connections,
environment and authorized plan reviewers. This document does not provision them.

Untrusted pull requests run credential-free validation only. A protected planning path
must verify the exact revision and its code are trusted before giving a job Azure access
or protected inputs; a branch name alone is not sufficient. An authenticated GitHub code
review by an authorized reviewer establishes trust in the exact PR revision before planning.
If the revision changes, a new code review is required. Review of the generated plan is
separate; deployment of that same approved plan after the required merge does not require
another plan approval. Restrict changes to pipeline
definitions and dependencies, and fail closed when trust cannot be established. Restrict
plan files, rendered plans, logs and private dashboard input to authorized users and jobs.
The validation pipeline must be a separate pipeline with no authorized Azure service
connections, secret variable groups, private inputs or privileged agent pools. Enforce
those restrictions in Azure DevOps independently of the PR-controlled YAML. Its ephemeral
agent initializes providers with `-backend=false` and never initializes the backend.

The planning definition is intentionally not PR-triggered directly. Before enabling it,
the `Fabric` project must protect its definition branch, its trust-policy secure file, the
`fabric-sc` connection and the agent pool with resource permissions and branch/template
checks outside PR-controlled YAML. The trust-policy file must restrict the repository,
definition branches, PR target branches, environments and authorized GitHub reviewers;
the existing GitHub service connection supplies authenticated GitHub review access. Its
checkout credential is retained only in the trusted review job and removed immediately
after the review and optional preview. A trusted orchestrator must
queue the protected definition for each reviewed PR revision. Until those external
controls and the remaining safety scripts are established, planning must remain disabled.
The optional synthetic recreation preview runs after exact-revision code-review verification
and retrieves only the reviewed dashboard files from GitHub. It logs only a sanitized
result and retains no plan artifact; unrecognized revisions report the preview unavailable.
It does not bypass the unconditional stop before Azure authentication.

The workload deployment orchestrator composes the approval, saved-plan, freshness,
post-import, ownership, telemetry and group-deletion checks under a supplied lock. The
saved-plan reader hashes the artifact and uses `terraform show` with the pinned version;
its real-plan test uses only an isolated local fixture. Plan metadata and approval also
bind the exact freshness-baseline digest, which the orchestrator rechecks before apply.
The local plan-time helper compares resource and state observations before and after plan
generation. It still needs trusted collectors, complete scope, immutable protected files
and real pipeline wiring; matching observations cannot rule out transient changes.
The saved-plan helper is also local-only: it rejects key collisions, overrides the backend
to the existing account/container, suppresses inherited Terraform argument overrides, and
stores the plan and rendering outside the configuration. Its supplied key listing and
provider configuration still need independently authenticated, protected pipeline inputs.
The dashboard planning job is wired to prepare exact reviewed source bytes and a private
scope manifest, then invoke the two-import planning gate. The preparation helper retrieves
GitHub review evidence and matches a manifest SHA-256 digest to an authorized review of
the exact PR revision using `terraform-foundation-review-sha256: <lowercase digest>`.
It also verifies the six source hashes and binds the private input digest. These helpers
have only been exercised with local fixtures; the pipeline remains stopped before Azure
authentication until its external protection controls are verified.

An authenticated review and the manifest's completeness flags do not independently prove
reviewer ownership, complete resource or dependency coverage, or the absence of other
state owners. The runner repeats the strict live state-ownership check, which currently
blocks on opaque identities, and fails closed on unreviewed backend containers. Trusted
jobs must also protect temporary files and establish the remaining facts independently;
the group reader's completeness flags are not discovery by themselves. The freshness
baseline must include every existing managed
resource identifiable in the plan; that minimum does not establish complete dependency
coverage. Group deletion additionally requires each observed resource
to have an explicit delete in the reviewed plan, and rejects plans that also create or
replace managed resources. Jobs must protect artifact files against modification through
apply; a final digest check alone cannot prevent a later substitution. The deployment
draft retrieves a specified planning run and checks authenticated plan review and merged
revision evidence, then stops without Azure credentials or apply. It does not yet implement
protected locking, freshness collection, ledger persistence or automatic post-import
verification. The local `invoke-dashboard-post-import.ps1` helper can generate and check a
no-change plan against the two expected addresses while comparing the target state's
lineage, serial and digest before and after planning. Its caller must authenticate the
pending event, protect its inputs and outputs, hold the state lock, and retain the evidence;
those controls are not supplied by the helper or wired into the draft pipeline.

The read-only ARM observation helper hashes explicitly supplied resources and never
claims complete discovery. It does not enumerate child resources or external dependencies,
and it does not compare the contents of unrelated state blobs. Coverage and data-plane
verification must be established separately before any teardown or apply is enabled.
The unrelated-backend-blob helper separately compares two complete, repeated listings of
all current blobs except the exact target key, using names, ETags and lengths without reading
state contents. It has not been wired into a protected job; trusted storage and authenticated
collection are required. Matching snapshots cannot exclude transient changes or changes in
other state locations, and blob metadata does not establish lifecycle ownership.
The freshness observation's `ScopeComplete` switch is an attestation, not discovery;
only a trusted caller with independently established plan scope may set it.
The post-import plan predicate accepts only the pinned Terraform JSON format and a
complete no-change plan containing the expected managed addresses. The trusted job must
generate and bind that result to the pending event and persist it in protected storage;
the predicate itself does not generate a plan or authenticate the event.
Plan metadata refuses repository and symbolic-link destinations, but that path check does
not establish access controls or durable retention; the job must supply protected storage.
Only the trusted plan job may create deployable-kind metadata. Preview outputs must be
kept in a separate protected location and labeled as previews; the kind check alone does
not authenticate an artifact's origin or prevent a trusted caller from mislabeling it.
An Azure DevOps approval ID alone is not a plan approval: the documented approval GET
response identifies approvers and status but does not itself bind an artifact digest or
pipeline run. The protected review process must establish and authenticate that binding
before it can populate approval evidence for the deployment predicate.

## Backend resource-group move

On 2026-12-30 the owner authorized a one-time direct move of `terraformsaeheus2` from
`terraform-rg` to `terraform-foundation-rg`, where `GlobalTerraformSecretsKV` already
exists. Azure confirmed the destination. Two account-scoped and one container-scoped role
assignment were recreated for the same principals and roles; all three are visible at the
new scopes. The eight state-container entries retained their pre-move ETags and lengths,
and the current identity can list them. No state was intentionally modified.

Repository backend references now use the new group. The open PR and other consumers may
still use old references; Azure DevOps code search did not establish complete coverage.
Effective data-plane access for the individual service principals and existing pipelines
remains unverified. A post-move role listing confirmed `fabric-sc` has an unconditional
Storage Blob Data Contributor assignment at the account's new scope; a role listing is not
an effective-access test. The direct move was a user-authorized exception for this operation,
not an authorization for later direct deployments.

See [Azure resource move guidance](https://learn.microsoft.com/azure/azure-resource-manager/management/move-resource-group-and-subscription#checklist-before-moving-resources).

Use workload identity federation or managed identity, never stored credentials. Keep shared
resources and the backend outside workload ownership. Grant no access until its owner
approves it; avoid account-key fallback.

The owner directed this implementation to reuse the existing `fabric-sc` connection. It is the proposed
connection: read-only discovery found subscription-level Contributor and RBAC Administrator
assignments and a direct Blob Data Contributor role covering the state container. Effective
access remains unverified. The constitution v4.0.0 permits these existing roles
for this feature only, subject to its required maintainer review; record the exception in
review and do not claim least-privilege access. The connection is
not authorized for the new pipeline by this document, and its broad permissions must not be
changed without separate approval.

An authorized reviewer approves the exact saved plan and target before the required
reviewed merge. After merge, the protected deployment path must verify the approved
artifact, promoted content, target, state, trust and safety checks before applying it.
It must not replace the plan or require a second approval for that same plan. See
`specs\001-terraform-foundation\contracts\pipeline-review.md` for the full contract.
