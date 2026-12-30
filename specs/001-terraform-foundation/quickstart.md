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
   A subsequent read-only classification found five state documents and three directory
   markers in the existing container. Opaque instances include Azure AD, Fabric, REST API,
   null-resource and storage URL identities. Their presence remains a blocker; these type
   labels alone do not prove that the pilot is unowned or that dependencies are complete.
   A string-level inspection of the REST and null-resource instance attributes found no
   exact dashboard identity, but some contain ARM-shaped references. This limited check
   does not establish what their providers or provisioners can change and does not resolve
   existing-state ownership or external deployment behavior.
5. The user confirmed ownership of the subscription's resources. Review the dashboard
   pilot's dependencies and group contents, and
   select one low-risk shared-resource pilot subject to the same ownership and state checks.
   Approve a separate isolated disposable test scope. Treat the subscription as production.
   A read-only ARM query returned inherited management-group and subscription policy
   assignments for the pilot; their effective implications still require review.
6. Treat the draft AzAPI dashboard root and its local test as historical evidence, not the
   revised pilot. The HCL-only export and isolated preview described below are preparation,
   not approval to import. Retain the required private dashboard input in approved protected
   storage and provide it only to trusted pipeline jobs after review.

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

## HCL-Only Export

An isolated private HCL-only export of the dashboard and its resource group mapped both
to AzureRM 4.80.0 resources; its skipped-resource file had no resource entries. The
dashboard properties include external Data Factory references and must remain private.
The export-derived repository draft validates with Terraform 1.13.4. A separate local-state
preview using the extracted private input showed exactly two imports, no managed-resource
changes and no drift. Neither preview nor export applied changes or initialized the existing
backend. The mapping, sensitivity, dependencies and sanitized revision still require the
specified review; ownership, protected input storage and target-state acceptance remain open.

Prerequisites: review the selected pilot IDs, confirm the target subscription, use an empty
private directory outside the repository with no existing backend, and ensure the operator
has read access. Terraform 1.13.4 and `aztfexport` v0.20.0 are installed locally; the latter
reports AzureRM 4.80.0 as its default. A local preview is not proof of target-state acceptance.
Do not use `--append`, `--overwrite`
or a remote backend during export. Check inherited Terraform and exporter environment
overrides before running, and protect the output and logs as potentially sensitive.

From a trusted PowerShell session, substitute the reviewed values and run only after the
prerequisites above are met:

```powershell
$SubscriptionId = '<reviewed-subscription-id>'
$ExportDir = '<empty-private-directory-outside-repository>'
$PilotResourceIds = @('<reviewed-resource-id-1>', '<reviewed-resource-id-2>')
aztfexport resource --subscription-id $SubscriptionId --provider-name azurerm `
  --provider-version 4.80.0 --hcl-only --non-interactive --output-dir $ExportDir `
  @PilotResourceIds
if ($LASTEXITCODE -ne 0) { throw 'HCL-only export failed; do not proceed to import.' }
```

Expected: generated HCL and a resource mapping in the private directory, plus a skipped
resources file if applicable; existing backend state is unchanged. Check every selected
resource, mapping, unsupported or skipped entry, write-only property and external
dependency. Document and review alternatives where needed. Sanitize generated content
before it enters Git and create explicit import blocks from the approved mappings. Never
use exporter state-writing modes as a substitute for the reviewed import-only pipeline plan.

After a reviewed configuration and provider lock exist, validate the sanitized root without
initializing the remote backend. Run from that root:

```powershell
terraform fmt -check -recursive
if ($LASTEXITCODE -ne 0) { throw 'Formatting check failed.' }
terraform init -backend=false -lockfile=readonly
if ($LASTEXITCODE -ne 0) { throw 'Backend-free initialization failed.' }
terraform validate
if ($LASTEXITCODE -ne 0) { throw 'Configuration validation failed.' }
```

Expected: all commands succeed without using the target backend. This is configuration
validation only; it is not an import, a no-change verification, or deployment approval.

## Implementation Acceptance (Later, Not Performed by Planning)

1. Use the existing GitHub and `fabric-sc` service connections only after the selected
   Azure DevOps `Fabric` project protects identities, environments, pipeline definitions,
   reviewers and artifacts. Prefer built-in checks when they meet the contract. No new
   pipeline has been created or authorized; run non-deploying validation before enabling one.
2. Verify a PR generates a restricted plan and rendering. Approving a plan authorizes only
   that exact plan and environment. Exercise mismatch, changed revision, stale state,
   protected-resource deletion, missing approval and an unmerged PR; each must block
   execution. Verify the approved PR merged to the required branch and its promoted tree
   matches before CD applies the same plan, without another approval for that plan.
3. After the ownership/key gates pass, configure the trusted Azure DevOps identity with
   resource read and state-container write/lease access, applying the scoped `fabric-sc`
   exception in constitution principle VII where used, and supply the
   any protected input required by the revised export. Review a plan for the two imports with zero Azure resource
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
- Inventory any required protected inputs and their approved storage, authorized readers,
  versions and recovery owners without putting contents in Git or public artifacts. Check
  whether the new dashboard export still requires a private template; its external Data
  Factory reference must remain available and outside workload ownership.
- Identify workload data, backup and restore responsibilities, external references,
  identities, access, DNS/network dependencies and recovery order before choosing a
  recreation exercise. A configuration preview cannot verify data restoration,
  availability, permissions or downstream behavior.
- Where a safe provider and inputs are available, preview creation only in a trusted,
  isolated temporary configuration with a local empty state and import blocks removed
  only from that copy. Never access existing state or apply the preview, and restrict
  its inputs, logs and outputs. A preview is not an approved deployable plan; if this
  isolation cannot be established, report that the preview is unavailable. The earlier
  AzAPI dashboard mock-provider test used synthetic inputs, not the private template or live
  Azure, and does not validate the revised export or replace the general preview workflow.
- The AzureRM dashboard fixture test runs a local mock-provider creation preview with
  synthetic input and no import blocks. It produces no deployable plan and does not use
  live Azure or private inputs; it verifies the two-resource configuration shape only.
  The separate local import preview above used protected live-derived properties, was not
  applied, and is likewise not a recovery or availability test.
- The existing `Get-RecreationPreview` supports only the earlier exact AzAPI dashboard
  draft and provider lock. It does not validate the revised AzureRM export, establish
  recovery, or integrate with the pipeline; reassess it rather than assuming it applies.
- A suitable representative real test is a newly created test-only resource group and
  empty storage account using independently approved names, ownership, access and an
  unused state key. It contains no production data or shared resources. Review create,
  destroy, recreate and cleanup plans separately, with actual group contents and
  dependencies checked before deletion and protected resources and unrelated states
  compared throughout. Until scope, key, pipeline and each plan are approved, use
  synthetic fixtures and do not delete or change existing resources.
