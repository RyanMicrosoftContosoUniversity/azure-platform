# Tasks: Terraform Foundation

**Input**: `specs\001-terraform-foundation\spec.md`, `plan.md`, `research.md`,
`data-model.md`, `contracts\pipeline-review.md`, and `quickstart.md`.

**Baseline**: The user confirmed subscription ownership and identified the existing
`terraformsaeheus2` account as the sole Terraform state account; read-only discovery found
`tf-state-container`. The dashboard and its resource group remain the provisional workload pilot, and
the previous AzAPI draft and local test are historical evidence, not acceptance of the
export-first design. The strict ownership check remains incomplete because some state
instances have opaque identities. Two new Azure DevOps definitions exist with disabled queues
and no GitHub connection authorization; no target-backend import has occurred. Earlier isolated tests passed, but must be reassessed
against the revised implementation. Checked items below describe verified work, not approval
to import or deploy.

**Safety**: Reuse the existing account and container; do not provision another backend,
modify pre-existing state, expose secrets or private artifacts in Git, or destroy shared
resources. Apply only exact reviewed plans through the protected Azure DevOps path. Real
imports and test-workload operations require their specified reviews and approvals.
Prefer built-in Azure DevOps controls where they meet the gates; retain or add only the
minimal custom automation needed for unmet requirements.

**Format**: `- [ ] T### [P?] [US#?] Description with file path`. `[P]` indicates independent
work on different files after its stated prerequisites. Tests below cover explicit
acceptance scenarios; extend existing suites where possible.

## Phase 1: Setup

- [X] T001 Record the installed Terraform 1.13.4 and `aztfexport` v0.20.0 with its AzureRM 4.80.0 default as unverified initial candidates in `specs\001-terraform-foundation\research.md`.
- [X] T002 Ignore common local state, plan and credential filename patterns and the private dashboard input using `.gitignore` and `stacks\resource-groups\dashboards\.gitignore`.
- [X] T003 Record the owner's backend and ownership confirmation, one-container discovery and remaining opaque-state uncertainty in `specs\001-terraform-foundation\quickstart.md`.

## Phase 2: Foundational Inventory and Trust

**Goal**: Preserve the reviewed stack-map baseline and establish safe, scoped preparation
without treating unresolved ownership as approval for a state operation.

- [X] T004 Reconcile the private inventory and decided stack map with current read-only evidence, recording classifications, coverage gaps, unique proposed keys and shared dependencies in `specs\001-terraform-foundation\plan.md` and protected evidence; propose all discovered Log Analytics workspaces for shared observability while holding uncertain ownership for review, and apply `Inventory Record.Identity`, `Inventory Record.Classification`, `Inventory Record.Invariant`, `Stack.Identity`, `Stack.Relations`, `Stack.Lifecycle`, `Dependency.Fields` and `Dependency.Invariant` from `specs\001-terraform-foundation\data-model.md` without importing or scaffolding the full subscription.
- [X] T005 [P] Extend `tests\inventory\test-state-ownership.Tests.ps1` only as needed to cover opaque or non-ARM identities, incomplete listings, duplicate ownership and key collisions; retain fail-closed behavior and do not infer ownership from an unrecognized identifier.
- [X] T006 Evaluate existing scripts, tests and pipeline drafts against `specs\001-terraform-foundation\contracts\pipeline-review.md`; record a concise reuse, replace or retire decision for each control in `pipelines\README.md`, preferring built-in checks without removing protection prematurely.
- [ ] T007 Establish or obtain the required maintainer review of constitution v4.0.0, GitHub revision-review access and protected Azure DevOps `Fabric` definitions, connections, agent pool, environments and artifacts; document verified access and remaining blockers in `pipelines\README.md` without adding roles or exposing credentials to untrusted PRs.
- [ ] T037 Complete verification of the owner-authorized direct move of `terraformsaeheus2` from `terraform-rg` to `terraform-foundation-rg`. The account moved, three scoped role assignments were recreated, eight blob entries retained their ETags and lengths, and repository backend references were updated; verify individual service-principal effective access and other existing consumers before closing this task. No other backend was created.

## Phase 3: User Story 1 - Separate Shared and Workload Lifecycles (P1)

**Goal**: Provide protected plan/deployment controls and adopt one independently owned
shared-resource pilot into its own state without Azure resource changes.

**Independent test**: A shared import-only plan and subsequent no-change verification
succeed in a new shared key; workload-only changes exclude protected resources, while
missing trust, approvals, ownership, freshness or state evidence block deployment.

- [ ] T008 [P] [US1] Extend `tests\ci\pipeline-contract.Tests.ps1` for the revised native-control path, including untrusted revisions, exact plan and baseline digests, wrong run or target, missing approval, stale state, interruption and per-state serialization.
- [X] T009 [P] [US1] Extend `tests\ci\test-plan-safety.Tests.ps1` for shared or foreign resources, unresolved ownership and group-deletion cascades using isolated fixtures and the revised provider-neutral plan format.
- [X] T010 [US1] Update `pipelines\terraform-validation.yml` and its existing validation helper to support the pinned reviewed provider locks without Azure credentials, private inputs or backend initialization; validate `scripts\ci\test-repository-content.ps1` still blocks sensitive Git artifacts. Local validation passed for all four roots; Azure DevOps compilation remains unverified while the definition is disabled.
- [ ] T011 [US1] Implement the trusted revision and affected-stack planning path in `pipelines\terraform-plan.yml` using protected Azure DevOps resources and existing service connections; authenticate an authorized human review of the exact PR revision before providing Azure credentials, require a fresh review after revision changes, and generate one restricted saved plan, rendering and freshness baseline per affected stack/environment. Copilot review is optional.
- [ ] T012 [US1] Bind authenticated reviewer approval to the exact run, PR revision/tree, target, state, saved-plan and baseline digests in `pipelines\terraform-plan.yml` and `pipelines\terraform-deploy.yml`; implement `Plan Approval.Fields`, `Plan Approval.Invariant` and `Plan Approval.Transition` from `specs\001-terraform-foundation\data-model.md`, and verify approval-to-run evidence rather than assuming a native approval binds the artifact.
- [ ] T013 [US1] Implement protected sequential per-state Azure DevOps locking and Terraform backend locking in `pipelines\terraform-deploy.yml`; hold the Azure DevOps lock through preflight, apply and post-import verification, use backend locking for Terraform operations, verify the approved artifact, merge, target and ownership, and compare relevant resources read-only against the approved baseline before apply. Block detected drift or unverifiable freshness; never silently replan or require a second approval.
- [ ] T014 [US1] Implement and exercise a durable protected import-event ledger in `pipelines\terraform-deploy.yml` and `pipelines\README.md`, applying `Pilot and Disposable Workload.Import verification` from `specs\001-terraform-foundation\data-model.md`; persist pending before apply, automatically record no-change verification and block subsequent applies for missing, altered, deleted or incomplete history, including interrupted runs.
- [ ] T015 [US1] Integrate fail-closed workload ownership, protected-resource and immediately-before-delete group/dependency checks into `pipelines\terraform-deploy.yml`; preserve the affected Fabric pause-app block, obtain separate authorization before reconciling its external source with Fabric-LAW, and record unresolved external deployment controls in `specs\001-terraform-foundation\quickstart.md` without changing existing state.
- [ ] T016 [US1] Select and review one low-risk existing shared-resource pilot, including ownership, dependencies, inherited controls, existing-state findings and an unused isolated key; record sanitized results in `specs\001-terraform-foundation\quickstart.md` and implement `Pilot and Disposable Workload.Shared pilot` from `specs\001-terraform-foundation\data-model.md` without authorizing import.
- [ ] T017 [US1] Export only the selected shared pilot using `aztfexport --hcl-only` in a new protected empty directory; review mapping, omissions, provider support and sensitive output, documenting an alternative if needed in `specs\001-terraform-foundation\quickstart.md`; implement `Export Review.Fields`, `Export Review.Invariant` and `Export Review.Transition` from `specs\001-terraform-foundation\data-model.md` without writing existing state.
- [ ] T018 [US1] Place sanitized reviewed shared-pilot HCL, pinned provider lock and explicit import block in the appropriate root under `stacks\governance`, `stacks\shared-networking` or `stacks\shared-observability`; inspect any module's transitive provider dependencies, preserve shared-resource deletion protection and use a verified unused key.
- [ ] T019 [US1] After all trust, ownership, ledger, key and access gates pass, review the exact one-resource import-only plan in `pipelines\terraform-plan.yml`, apply that approved artifact through `pipelines\terraform-deploy.yml`, and automatically record target-state no-change verification without changing pre-existing states.

## Phase 4: User Story 2 - Import a Pilot Without Changes (P1)

**Goal**: Adopt the selected dashboard and its group using reviewed export-derived
configuration and a new isolated state, without changing the existing Azure resources.

**Independent test**: The reviewed plan contains exactly the two intended imports and no
resource creates, updates, deletes or replacements; the target-state post-import plan has
no changes. The earlier local AzAPI test does not satisfy this test.

- [X] T020 [US2] Run the scoped `aztfexport` HCL-only procedure from `specs\001-terraform-foundation\quickstart.md` for the selected dashboard and group in a new private empty directory; review mapping, skipped resources, secrets and external references, and document a reviewed provider alternative if AzureRM cannot represent them, applying `Export Review.Fields`, `Export Review.Invariant` and `Export Review.Transition` from `specs\001-terraform-foundation\data-model.md`.
- [X] T021 [US2] Extend `tests\dashboard\dashboard-stack.Tests.ps1` and `tests\ci\test-pilot-import-plan.Tests.ps1` for the reviewed exported resource addresses, external Data Factory references, group deletion protection, missing or extra imports and all unexpected Azure changes.
- [X] T022 [US2] Replace or adapt the earlier draft with reviewed sanitized export-derived HCL and explicit import blocks in `stacks\resource-groups\dashboards\main.tf`, `stacks\resource-groups\dashboards\imports.tf` and `stacks\resource-groups\dashboards\versions.tf`; pin tested provider versions and lock, and retain the group deletion guard.
- [ ] T023 [US2] Determine whether the revised dashboard configuration needs private inputs; if so, protect their durable storage, trusted-job access and plan/apply binding in `stacks\resource-groups\dashboards\README.md`, `pipelines\terraform-plan.yml` and `pipelines\terraform-deploy.yml`, implementing `Protected Dashboard Input.Fields` and `Protected Dashboard Input.Invariant` from `specs\001-terraform-foundation\data-model.md`.
- [ ] T024 [US2] After T004's inventory and stack-map review, confirm the provisional dashboard pilot selection; resolve opaque existing-state identities, verify complete resource/dependency and inherited-control coverage, recheck an unused new key and record owner approval of the selected scope in protected evidence referenced by `specs\001-terraform-foundation\quickstart.md`; implement `Pilot and Disposable Workload.Pilot` and `Pilot and Disposable Workload.Transition` from `specs\001-terraform-foundation\data-model.md` without treating owner identification alone as import approval.
- [ ] T025 [US2] Verify the protected pipeline identity's effective resource-read and existing-backend data-plane write/lease access, and enforce the exact two-import, zero-change gate in `pipelines\terraform-plan.yml`; do not change existing state or add permissions without separate authorization.
- [ ] T026 [US2] After US1 controls and T020-T025 pass, review and apply only the exact approved dashboard import-only plan through `pipelines\terraform-deploy.yml`, then automatically record the target-state no-change verification before any later apply.

## Phase 5: User Story 3 - Recreate a Disposable Workload Safely (P2)

**Goal**: Create, destroy, recreate and clean up an approved isolated test workload
without changing protected shared resources or unrelated states.

**Independent test**: Separately reviewed plans operate only on the approved disposable
scope; the workload is available after recreation and protected resources and unrelated
states are unchanged after each operation.

- [ ] T027 [US3] Approve an isolated test-only group, empty storage account, owner, dependencies and independent unused key; document scope and recovery needs in `stacks\resource-groups\disposable-test\README.md` and implement `Pilot and Disposable Workload.Disposable workload` from `specs\001-terraform-foundation\data-model.md`.
- [ ] T028 [US3] Add focused isolated coverage in `tests\disposable\disposable-stack.Tests.ps1` for the approved scope, separate state and shared-resource exclusions, and extend `tests\ci\test-shared-infrastructure.Tests.ps1` for missing, changed or incomplete protected-resource and unrelated-state evidence.
- [ ] T029 [US3] Define only approved empty test resources, compatible pinned providers and a partial existing-backend configuration in `stacks\resource-groups\disposable-test\main.tf` and `stacks\resource-groups\disposable-test\versions.tf`; use compatible AVMs when required, check their provider dependencies before adoption and block incompatible dependencies, and keep production data and shared resources outside the lifecycle.
- [X] T030 [US3] Provide non-destructive configuration and recreation previews for the existing dashboard pilot where practical, using isolated state and synthetic or protected inputs; evaluate whether `scripts\ci\get-recreation-preview.ps1` supports the revised configuration, separate previews from deployable plans, and document unsupported cases and recovery limitations in `specs\001-terraform-foundation\quickstart.md`.
- [ ] T031 [US3] After scope, key, pipeline and identity gates pass, use `pipelines\terraform-deploy.yml` to review and apply the approved test-workload creation plan and record protected-resource and unrelated-state baseline evidence.
- [ ] T032 [US3] Through `pipelines\terraform-deploy.yml`, independently review, approve and apply the exact destroy and recreation plans; enumerate actual group contents and dependencies immediately before deletion, confirm availability after recreation, and compare shared resources and unrelated state after each operation.
- [ ] T033 [US3] Through `pipelines\terraform-deploy.yml`, apply a separately reviewed cleanup plan for only the isolated test resources and verify protected shared resources and unrelated state remain unchanged.

## Phase 6: Polish and Cross-Cutting Validation

- [ ] T034 Retire only demonstrably redundant custom automation and update dependent call sites and tests under `scripts\ci`, `scripts\inventory`, `pipelines` and `tests` after T006 and replacement controls are verified; preserve any control not yet equivalently covered.
- [X] T035 Update `pipelines\README.md`, `stacks\resource-groups\dashboards\README.md` and `specs\001-terraform-foundation\quickstart.md` with sanitized export, access, recovery, pipeline and acceptance results; never commit private outputs.
- [X] T036 Run relevant isolated tests, backend-free Terraform formatting and validation, and all applicable scenarios in `specs\001-terraform-foundation\quickstart.md`; verify protected artifact retention and record remaining blockers without modifying existing state.
- [ ] T038 Prepare subscription-wide HCL-only recovery exports and provisional stack allocations before the dashboard import is proven, as requested by the owner; retain reviewed non-secret configuration in Git, parameterize private references, obtain secrets from the approved store, document external dependencies, and verify import-only and recreation previews before adoption. Keep service-managed and otherwise unresolved items out of active stack ownership until reviewed.

## Dependencies and Execution Order

- Phase 1 establishes the recorded baseline. Phase 2 reconciles discovery, protects trust
  and identifies reusable controls; unresolved classifications are retained as blockers,
  not silently approved or used to halt independent read-only work.
- US1 provides the trusted plan/apply and shared-state path. US2 and US3 preparation can
  proceed after their required scope inputs are available; actual state operations require
  the US1 controls, their own ownership/key evidence, and separate plan approvals.
- Within US1, T008 and T009 may proceed in parallel; T010-T015 integrate the resulting
  controls. T016 precedes T017-T019. T020 and T024 address distinct workload preparation
  and may proceed independently when they do not edit the same evidence or files.
- Within US2, T020 precedes export-derived configuration and provider-specific tests;
  T023 is conditional on the actual export. T026 follows US1 and all workload gates.
- Within US3, T027 precedes the approved test configuration; T031-T033 run in order,
  with each reviewed operation independently gated. T034 runs only after equivalent
  protection is verified, not merely because the old implementation is inconvenient.

## Parallel Examples

- US1: T008 and T009 extend separate pipeline-contract and plan-safety test files.
- US2: T020 can prepare a private export while T024 independently investigates state
  ownership, provided their evidence outputs are kept separate until consolidation.
- US3: After T027, tests in T028 and isolated preview evaluation in T030 can be prepared
  independently if they do not modify the same files or depend on unfinished configuration.

## Implementation Strategy

1. Retain the verified setup baseline and resolve foundation gaps without changing Azure.
2. Deliver US1 as the MVP: protected native-first plan/apply controls and one reviewed
   shared-resource adoption with a no-change verification.
3. Prepare the dashboard export in parallel where safe, then complete US2 through the same
   protected pipeline. A local preview or import test is not target-state acceptance.
4. Complete US3 using separately reviewed create, destroy, recreate and cleanup plans;
   simplify obsolete automation only after equivalent controls and acceptance tests pass.
