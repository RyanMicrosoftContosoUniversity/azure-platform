# Azure DevOps connection and trust requirements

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
access remains unverified. The constitution v3.0.0 amendment permits these existing roles
for this feature only, subject to its required maintainer review; record the exception in
review and do not claim least-privilege access. The connection is
not authorized for the new pipeline by this document, and its broad permissions must not be
changed without separate approval.

An authorized reviewer approves the exact saved plan and target before the required
reviewed merge. After merge, the protected deployment path must verify the approved
artifact, promoted content, target, state, trust and safety checks before applying it.
It must not replace the plan or require a second approval for that same plan. See
`specs\001-terraform-foundation\contracts\pipeline-review.md` for the full contract.
