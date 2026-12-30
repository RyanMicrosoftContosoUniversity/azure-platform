# Azure DevOps connection and trust requirements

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
No deployment pipeline is implemented or authorized.

Read-only discovery found ready GitHub and `fabric-sc` service connections, but no
registered Terraform pipeline. The current GitHub identity has repository `READ` access;
its branch-protection lookup returned HTTP 404, which does not establish whether protection
exists. Maintainer review of constitution v4.0.0, GitHub revision-review access and the
required protected Azure DevOps resources remain unverified. These are blockers to the
trusted path, not permissions to weaken or bypass it.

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
stack's lifetime. Policy administration, independent deletion detection, writer permissions
and recovery remain to be designed and verified; in particular, `fabric-sc` has broad
existing permissions and must not be assumed unable to alter the store or its policy.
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
The dashboard-only planning orchestrator composes these helpers and enforces the two-import
gate; it is not wired to the pipeline. Its scope-completeness flag, ownership assignments,
private-input identity and revision/tree must come from independently authenticated review,
and the temporary output directory must have protected permissions. A caller-supplied flag
is not itself proof of any of those controls.
The pilot-review binding predicate can match a private manifest's exact SHA-256 digest to
an authorized review of the exact PR revision using a single review-body line of the form
`terraform-foundation-review-sha256: <lowercase digest>`. It does not retrieve or authenticate
the reviews itself, validate the manifest's claims, protect the manifest, or establish that a
reviewer is the resource owner. A protected job must supply freshly authenticated review
evidence, verify owner authority and manifest completeness, and recheck the protected bytes
before use. This predicate is not wired into the planning pipeline.
The orchestrator has otherwise
been exercised only with local fixtures. It does not authenticate supplied evidence,
establish complete resource/dependency coverage, acquire a distributed lease or persist
an import ledger. Trusted jobs must establish those facts from protected sources before
these checks can authorize deployment; the group reader's completeness flags are not
discovery by themselves. The freshness baseline must include every existing managed
resource identifiable in the plan; that minimum does not establish complete dependency
coverage. Group deletion additionally requires each observed resource
to have an explicit delete in the reviewed plan, and rejects plans that also create or
replace managed resources. Jobs must protect artifact files against modification through
apply; a final digest check alone cannot prevent a later substitution. The Azure DevOps
deployment pipeline is not implemented.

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
