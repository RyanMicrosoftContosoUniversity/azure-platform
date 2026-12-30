# Tasks: Terraform Foundation

**Input**: `specs\001-terraform-foundation\spec.md`, `plan.md`, `research.md`,
`data-model.md`, `contracts\pipeline-review.md`, and `quickstart.md`.

**Format**: `- [ ] T### [P?] [US#?] Description with file path`. `[P]` marks
work on different files that can proceed in parallel once its prerequisites are met.
Write each phase's isolated tests before new implementation and verify that they fail
for the intended missing behavior; preserve tests that already pass for the existing draft.

**Current baseline**: The selected dashboard stack already has draft configuration and
import blocks. Formatting, validation, and an isolated local import/no-change test passed;
dashboard drift was also detected in a separate preview. Five state documents in the
specified container were checked, but other state locations and the final key remain
unverified. The actual backend has not been imported. Preserve the existing draft rather
than recreating it; no Azure changes or state operations are authorized by this checklist.
The owner has decided the private CSV stack map; individual ownership, dependencies and
state membership remain adoption checks. Treat the subscription and pilots as production.

**Safety**: Keep detailed inventory, dashboard inputs, state, plan files and credentials
outside Git. Do not change existing state, create another backend, import unresolved or
already-owned resources, or bypass the reviewed Azure DevOps workflow. Actual imports
and create/destroy/recreate operations require completed gates and explicit approval.

## Phase 1: Setup

- [X] T001 Review the existing dashboard root, pinned Terraform/AzAPI versions and provider lock in `stacks\resource-groups\dashboards\versions.tf`; retain the draft and document any necessary corrections in `stacks\resource-groups\dashboards\README.md`.
- [X] T002 Ensure state, plans, credentials, local inputs and the private dashboard template remain untracked by updating `.gitignore` and `stacks\resource-groups\dashboards\.gitignore` as needed, without committing sensitive data.
- [X] T003 Document the required protected GitHub-to-Azure DevOps connection, trusted planning path, OIDC/managed identity, least-privilege scopes and approval ownership in `pipelines\README.md`; do not provision access or credentials without authorization.

## Phase 2: Foundational Inventory and Ownership Gates

**Goal**: Reconcile the decided stack map with the inventory and complete remaining
read-only ownership and coverage checks before further scaffolding or actual import.

**Independent test**: Reconcile every discovered record to one proposed stack or an
explicit external, provider-managed or unresolved classification; verify unique proposed
keys, dependencies, coverage gaps and shared-observability workspace proposals.

- [X] T004 Add isolated tests in `tests\inventory\get-inventory.Tests.ps1` for pagination, scope, missing permissions, partial results and the absence of mutation calls in `scripts\inventory\get-inventory.ps1`.
- [X] T005 Add tests in `tests\inventory\get-stack-map.Tests.ps1` for duplicate ownership, unique keys, all-workspace classification, external backend protection, unresolved subscription-scoped items and mixed-ownership resource groups.
- [X] T006 Add tests in `tests\inventory\test-state-ownership.Tests.ps1` for exact resource IDs, conflicting ownership, unreadable/unsupported state, unknown locations and key collisions; all uncertain cases must block adoption.
- [X] T007 [P] Implement paginated, subscription-scoped, read-only Resource Graph/ARM discovery of resource groups, resources, relevant child resources and policy/role controls in `scripts\inventory\get-inventory.ps1`; require a private output location and record coverage failures. Implement `Inventory Record.Identity`, `Inventory Record.Classification`, and `Inventory Record.Invariant` according to `specs\001-terraform-foundation\data-model.md`.
- [X] T008 Implement resource-to-stack proposal and reconciliation in `scripts\inventory\get-stack-map.ps1`: preserve existing shared assignments and the external backend, default other group resources by resource group, propose all workspaces for shared observability and role assignments for governance, and leave ownership exceptions explicit. Implement `Stack.Identity`, `Stack.Relations`, and `Stack.Lifecycle` according to `specs\001-terraform-foundation\data-model.md`.
- [X] T009 [P] Implement read-only dependency discovery and coverage reporting in `scripts\inventory\get-dependencies.ps1`, including exact versus ancestor matches and provider-specific gaps. Implement `Dependency.Fields` and `Dependency.Invariant` according to `specs\001-terraform-foundation\data-model.md`.
- [X] T010 Implement an authorized, read-only existing-state and state-key collision review in `scripts\inventory\test-state-ownership.ps1`; inspect all known locations without exposing state contents, changing state or falling back to account keys.
- [X] T011 Reconcile the owner-decided private CSV map and dependency export with `scripts\inventory\get-stack-map.ps1`; review remaining workspace exceptions, provider-managed items, ownership and existing-state gaps, recording only a sanitized outcome in `specs\001-terraform-foundation\plan.md`.
- [X] T012 Record the selected pilot's ownership, external Data Factory references, resource-group contents, governance dependencies, remaining state locations and proposed unused key in protected review records referenced by `specs\001-terraform-foundation\quickstart.md`; do not treat selection or the prior local preview as import approval.

## Phase 3: User Story 1 - Separate Shared and Workload Lifecycles (P1)

**Goal**: Establish isolated roots, adopt one reviewed existing shared resource, and build
a trusted Azure DevOps plan/apply path without wholesale import of shared resources.

**Independent test**: One shared pilot is imported into a distinct state without Azure
resource changes and has a no-change verification. A workload-only plan excludes shared
resources; attempts to bypass trust, change the target, delete protected resources or
expose private inputs fail closed.

- [X] T013 [US1] Add tests in `tests\ci\get-affected-stacks.Tests.ps1` for multiple roots, shared-module consumers, unmapped changes, production-targeted feature PRs and explicit release targets.
- [X] T014 [US1] Add tests in `tests\ci\test-plan-safety.Tests.ps1` for protected resources, replacements, unclassified ownership, missing permissions and group-deletion cascades using `scripts\ci\test-plan-ownership.ps1` and `scripts\ci\test-group-deletion.ps1`.
- [X] T015 [US1] Add tests in `tests\ci\test-approved-plan.Tests.ps1` for changed PRs, unmerged or wrongly merged PRs, mismatched promoted content, stale state, detected drift, wrong target, revoked/missing approval, tampered artifacts and incompatible execution contexts.
- [X] T016 [US1] Add pipeline contract tests in `tests\ci\pipeline-contract.Tests.ps1` for approved-artifact use, blocking deployment before the required merge, per-state serialization, fail-closed checks, incompatible environments and untrusted-PR credential isolation.
- [X] T017 [US1] Add tests in `tests\ci\test-backend-key.Tests.ps1` for new-key collisions, valid already-adopted keys, duplicate assignments, wrong account/container, unavailable state listings and attempted use of another stack's state.
- [X] T018 [US1] Add tests in `tests\ci\test-repository-content.Tests.ps1` for tracked state, plans, private inputs and representative credential patterns, without embedding real secrets.
- [X] T019 [US1] Add tests in `tests\ci\test-shared-import-plan.Tests.ps1` requiring exactly the selected shared resource import and rejecting creates, updates, deletes, replacements and uncertain plan content.
- [X] T020 [US1] Add tests in `tests\ci\test-post-import-verification.Tests.ps1` for an initial import with no pending event, interrupted import apply, missing, failed, tampered or mismatched verification records, valid completed verification and later ordinary state changes.
- [X] T021 [US1] Add tests in `tests\ci\test-plan-freshness.Tests.ps1` for out-of-band resource changes, unavailable/incomplete refresh, changed state, unchanged baselines and attempted substitution of a new plan.
- [X] T022 [US1] Add tests in `tests\ci\test-provider-dependencies.Tests.ps1` for AVMs with transitive AzureRM dependencies, permitted AzAPI-only dependencies and explicit AzureRM approval.
- [X] T023 [US1] Add tests in `tests\ci\test-fabric-telemetry-baseline.Tests.ps1` proving affected deployments are blocked for unresolved or stale pause-app Terraform, unavailable evidence and a former-workspace association; allow a verified reconciled configuration and unrelated stacks.
- [X] T024 [P] [US1] Define an AzAPI-only, independently keyed governance root in `stacks\governance\versions.tf`, reusing the existing backend without initializing it or importing governance resources.
- [X] T025 [P] [US1] Define an AzAPI-only, independently keyed shared-networking root in `stacks\shared-networking\versions.tf`, reusing the existing backend without initializing it or importing networking resources.
- [X] T026 [P] [US1] Define an AzAPI-only, independently keyed shared-observability root in `stacks\shared-observability\versions.tf`, reusing the existing backend without initializing it or importing workspaces.
- [X] T027 [US1] Specify approved read-only cross-stack reference and lifecycle rules in `modules\README.md`, including the `Dependency` field constraints in `specs\001-terraform-foundation\data-model.md`; workload roots must not own their shared dependencies.
- [X] T028 [US1] Implement affected stack/environment discovery in `scripts\ci\get-affected-stacks.ps1`, including shared-module changes and explicitly selected targets; allow production feature PRs and fail if the affected set or target cannot be determined.
- [X] T029 [US1] Implement credential-free formatting, provider-lock and Terraform validation for untrusted PR changes in `pipelines\terraform-validation.yml`; keep backend initialization and private inputs out of that path.
- [ ] T030 [US1] Implement trusted-plan gating and existing service-connection selection in `pipelines\terraform-plan.yml`, using protected definitions, verified trusted revisions and approved provider/module sources rather than branch names alone; fail rather than exposing credentials or private inputs to untrusted PR code. Record the scoped `fabric-sc` exception in constitution principle VII.
- [ ] T031 [US1] Generate one saved plan and restricted readable rendering per affected stack/environment in `pipelines\terraform-plan.yml`; preserve compatible tool versions, platform, paths, subscription, locking and private inputs.
- [ ] T032 [US1] Implement restricted plan metadata and review-record generation in `scripts\ci\write-plan-metadata.ps1`, including protected input identity/digest and `Plan Approval.Fields`, `Plan Approval.Invariant`, and `Plan Approval.Transition` from `specs\001-terraform-foundation\data-model.md`; record reviewer and approval only when subsequently supplied by the protected review process.
- [ ] T033 [US1] Implement fail-closed workload-plan checks for changes to shared, protected, foreign-owned or unresolved resources in `scripts\ci\test-plan-ownership.ps1`, covering deletes and replacements without blocking separately authorized shared-stack changes.
- [ ] T034 [US1] Implement a read-only resource-group deletion preflight in `scripts\ci\test-group-deletion.ps1` that enumerates actual contents and dependencies, including resources absent from state, and blocks unknown, external, shared or out-of-scope items.
- [ ] T035 [US1] Implement exact artifact, digest, approval, authenticated PR merge into the required branch, promoted revision/tree, target, private-input identity, freshness and state-identity verification in `scripts\ci\test-approved-plan.ps1`; reject unmerged or mismatched content and never silently replan.
- [ ] T036 [US1] Implement a preflight in `scripts\ci\test-backend-key.ps1` that enforces the existing account/container, rejects existing keys for new adoption and duplicate assignments, permits a verified already-adopted key for its owner, and blocks uncertain ownership without creating a backend.
- [X] T037 [US1] Implement Git-tracked artifact and credential checks in `scripts\ci\test-repository-content.ps1`, blocking state, plans, private templates and identified secrets while requiring human review for uncertain content.
- [ ] T038 [US1] Implement protected, per-import-event verification records and the subsequent-apply gate in `scripts\ci\test-post-import-verification.ps1`; apply `Pilot and Disposable Workload.Import verification` from `specs\001-terraform-foundation\data-model.md`, persist a pending event before import apply, automatically record no-change verification, and fail closed after interruption or missing evidence without requiring a second approval for the same plan.
- [ ] T039 [US1] Implement read-only pre-apply refresh/comparison against the approved plan baseline in `scripts\ci\test-plan-freshness.ps1`; block detected drift, failed checks or unestablished required freshness without writing existing state or replacing the approved plan.
- [ ] T040 [US1] Implement module/provider dependency inspection in `scripts\ci\test-provider-dependencies.ps1` and invoke it before adoption and planning in `pipelines\terraform-plan.yml`; check transitive module requirements, require explicit approval for AzureRM and distinguish the Azure Storage backend from the AzureRM resource provider.
- [ ] T041 [US1] Implement the single-resource shared import-plan gate in `scripts\ci\test-shared-import-plan.ps1` and wire it into `pipelines\terraform-plan.yml` for the selected shared pilot's import; reject missing, extra or uncertain imports and all Azure resource changes.
- [ ] T042 [US1] Identify the Fabric pause app's Terraform source, ownership, existing state location and legacy deployment path through read-only review; record protected evidence and unresolved external deployment controls referenced by `specs\001-terraform-foundation\quickstart.md` without modifying existing state or Azure.
- [ ] T043 [US1] Update and review the affected Fabric pause-app Terraform source to match its current Fabric-LAW association without recreating the former workspace, recording verification in the protected review referenced by `specs\001-terraform-foundation\quickstart.md`; obtain separate authorization for edits outside this repository and do not change Azure or existing state.
- [ ] T044 [US1] Implement a fail-closed affected-stack deployment gate in `scripts\ci\test-fabric-telemetry-baseline.ps1` that blocks the pause app until its source is verified reconciled, including when evidence is unavailable; detect regression to the former workspace and leave unrelated stacks unblocked.
- [ ] T045 [US1] Implement serialized Azure DevOps deployment in `pipelines\terraform-deploy.yml`, triggering only after the required reviewed merge and approval, retrieving the exact approved artifact and invoking `scripts\ci\test-approved-plan.ps1`, `scripts\ci\test-plan-freshness.ps1`, `scripts\ci\test-post-import-verification.ps1`, `scripts\ci\test-plan-ownership.ps1`, the applicable `scripts\ci\test-fabric-telemetry-baseline.ps1` gate and applicable `scripts\ci\test-group-deletion.ps1` checks before apply; enumerate group contents immediately before deletion, persist pending import evidence before import apply and automatically record a no-change plan afterward. Never replace the reviewed plan or require a second approval for that same plan.
- [ ] T046 [US1] Run the non-deploying pipeline and safety scenarios in `specs\001-terraform-foundation\quickstart.md` using isolated fixtures; confirm every affected stack/environment gets a protected reviewed plan and that the backend and shared resources are outside workload ownership.
- [ ] T047 [US1] Select one existing low-risk shared-resource pilot and document its owner, dependencies, known state locations, isolated new key and approval gates in the protected review referenced by `specs\001-terraform-foundation\quickstart.md`; implement `Pilot and Disposable Workload.Shared pilot` from `specs\001-terraform-foundation\data-model.md` without authorizing import.
- [ ] T048 [US1] Configure only the selected shared pilot in the appropriate existing root: `stacks\governance\main.tf`, `stacks\shared-networking\main.tf` or `stacks\shared-observability\main.tf`; inspect AVM provider dependencies before selection, add protected import inputs, and preserve the resource from unintended deletion.
- [ ] T049 [US1] After the shared pilot's ownership, dependency, key, access and import-plan gates pass, use `pipelines\terraform-plan.yml` to review an exact one-resource import-only plan; apply that approved artifact through `pipelines\terraform-deploy.yml` to a new shared key and automatically record a no-change verification before any later apply.

## Phase 4: User Story 2 - Import a Pilot Without Changes (P1)

**Goal**: Adopt the selected dashboard and its resource group into a new isolated state
without changing Azure resources or any pre-existing state.

**Independent test**: The reviewed target-backend plan contains exactly two imports and
zero resource creates, updates or deletes; after the approved import-only apply, a fresh
plan reports no changes. The earlier temporary local test is not target-state acceptance.

- [X] T050 [P] [US2] Add portable mocked tests in `tests\dashboard\dashboard-stack.Tests.ps1` for the two intended resource addresses, external Data Factory references, dashboard body drift visibility and the resource-group deletion guard without embedding the private template.
- [X] T051 [US2] Add tests in `tests\ci\test-pilot-import-plan.Tests.ps1` for a valid two-import plan, missing/extra imports, resource changes and unreadable or uncertain plans.
- [X] T052 [US2] Review the existing direct-AzAPI resource group, dashboard and import blocks in `stacks\resource-groups\dashboards\main.tf` and `stacks\resource-groups\dashboards\imports.tf`; preserve the group deletion guard and document the incompatible dashboard AVM/schema fallback.
- [ ] T053 [US2] Retain the reviewed dashboard template in an approved protected location and document trusted-job access and recovery in `stacks\resource-groups\dashboards\README.md`; implement `Protected Dashboard Input.Fields` and `Protected Dashboard Input.Invariant` according to `specs\001-terraform-foundation\data-model.md`.
- [ ] T054 [US2] Implement protected template retrieval and content-identity binding for trusted jobs in `pipelines\terraform-plan.yml` and `pipelines\terraform-deploy.yml`; do not copy the template into Git, public artifacts or untrusted PR jobs.
- [ ] T055 [US2] Complete and obtain approval for the production pilot's owner, risk, references, existing-state findings and new key in the protected review referenced by `specs\001-terraform-foundation\quickstart.md`; implement `Pilot and Disposable Workload.Pilot` and `Pilot and Disposable Workload.Transition` from `specs\001-terraform-foundation\data-model.md`.
- [ ] T056 [US2] Verify the approved Azure DevOps identity has required resource-read and backend data-plane write/lease access, applying the scoped `fabric-sc` exception where applicable, and supply the verified new key and private input through `pipelines\terraform-plan.yml`; do not alter any existing state or add permissions without separate approval.
- [ ] T057 [US2] Implement and invoke the dashboard import-plan gate in `scripts\ci\test-pilot-import-plan.ps1` and `pipelines\terraform-plan.yml` for the pilot's import; require the two reviewed import addresses and reject all Azure resource creates, updates, deletes, replacements and unexpected actions.
- [ ] T058 [US2] After the pilot review, protected input, pipeline identity and import-plan gate are complete and explicitly approved, generate and review the Azure DevOps import-only plan for `stacks\resource-groups\dashboards\imports.tf`; apply only that exact approved plan to the verified new key, leaving all pre-existing states untouched.
- [ ] T059 [US2] After T058, automatically generate and record a fresh target-backend no-change plan in protected pipeline artifacts, with only a sanitized outcome in `specs\001-terraform-foundation\quickstart.md`; enforce the per-import gate before subsequent applies without requesting another approval of the same plan.

## Phase 5: User Story 3 - Recreate a Disposable Workload Safely (P2)

**Goal**: Prove a new disposable workload can be destroyed and recreated independently
without affecting shared infrastructure or unrelated state.

**Independent test**: Approved create, destroy and recreate plans affect only the test
workload; before and after each operation, protected shared resources remain unchanged.

- [ ] T060 [P] [US3] Add isolated tests in `tests\disposable\disposable-stack.Tests.ps1` for separate state, intended resource scope, shared-resource exclusions and use of the required provider/backend configuration.
- [X] T061 [US3] Add tests in `tests\ci\test-shared-infrastructure.Tests.ps1` for protected-resource changes, missing resources, insufficient read permissions and incomplete comparison coverage.
- [X] T062 [US3] Add tests in `tests\ci\test-recreation-preview.Tests.ps1` for a creation preview using isolated state and fixtures, excluded import blocks, protected inputs, no Azure mutation or existing-state access, blocked unsafe inputs, and rejection of preview artifacts as deployable plans.
- [ ] T063 [US3] Obtain approval for an isolated test-only group, empty storage account, owner, dependencies and independent unused key; document the sanitized scope in `stacks\resource-groups\disposable-test\README.md` and implement `Pilot and Disposable Workload.Disposable workload` according to `specs\001-terraform-foundation\data-model.md`.
- [ ] T064 [US3] Define the approved disposable root with pinned compatible Terraform/AzAPI versions and the existing partial backend in `stacks\resource-groups\disposable-test\versions.tf`; do not initialize or reuse existing state.
- [ ] T065 [US3] Define only approved empty test resources in `stacks\resource-groups\disposable-test\main.tf` using a compatible AVM after inspecting its provider dependencies or reviewed direct AzAPI; obtain explicit approval before adding AzureRM and keep real data and shared resources outside its lifecycle.
- [X] T066 [US3] Document recovery dependencies, protected input and state recovery needs, workload data and practical non-destructive recreation previews in `specs\001-terraform-foundation\quickstart.md`; identify suitable isolated representative tests for separately reviewed create and cleanup plans without deleting existing resources.
- [X] T067 [US3] Implement a non-destructive creation preview in `scripts\ci\get-recreation-preview.ps1` using an isolated temporary configuration and local state, excluding import blocks only in the temporary copy and initializing without the original backend; use trusted or mocked providers and inputs, never apply or access existing state, protect outputs, and report when a safe preview is not possible.
- [ ] T068 [US3] Integrate the optional recreation preview into `pipelines\terraform-plan.yml` with trusted-input controls and restricted output; keep preview artifacts separate from deployable approved plans and never trigger CD from them.
- [ ] T069 [US3] Where a representative real test is suitable, configure an isolated test resource in `stacks\resource-groups\disposable-test\main.tf` with approved test-only inputs and no existing-resource deletion; otherwise document why a non-destructive preview or mock is used in `stacks\resource-groups\disposable-test\README.md`.
- [ ] T070 [US3] Implement read-only before/after protected-resource verification in `scripts\ci\test-shared-infrastructure.ps1`, covering shared networking, DNS, Bastion, Fabric-LAW, policies, backend and relevant cross-stack dependencies without disclosing sensitive data.
- [ ] T071 [US3] After the scope, ownership and key gates pass and a deployment identity compliant with constitution principle VII is approved, use `pipelines\terraform-deploy.yml` to review and apply the approved test-workload creation plan; record protected-resource baseline evidence in restricted artifacts.
- [ ] T072 [US3] After independently reviewing and approving each plan, use `pipelines\terraform-deploy.yml` to destroy and recreate only the disposable workload; verify it is available again, check group contents before deletion and compare protected resources and unrelated state after each operation.
- [ ] T073 [US3] After the recreation check, use a separately reviewed cleanup plan in `pipelines\terraform-deploy.yml` to remove only the isolated test resources; recheck group contents and confirm protected resources and unrelated states remain unchanged.

## Phase 6: Cross-Cutting Validation

- [ ] T074 Run formatting, validation and the relevant isolated tests for `stacks\resource-groups\dashboards\versions.tf`, `stacks\resource-groups\disposable-test\versions.tf` and `scripts\ci\` without accessing or changing existing state.
- [ ] T075 Verify the complete acceptance scenarios and protected artifact retention in `specs\001-terraform-foundation\quickstart.md`; document sanitized results and unresolved blockers without committing private data.
- [X] T076 Review `specs\001-terraform-foundation\plan.md` against the constitution, GitFlow, provider/version pins and conditional subscription-vending requirements; do not provision subscriptions or expand this feature into vending.

## Dependencies and Execution Order

- Phase 1 precedes Phase 2. Phase 2 completes the inventory/map milestone and blocks
  further scaffolding and real adoption; the existing dashboard draft remains a draft.
- US1 follows the foundational gates. US2 requires the US1 trusted plan/deployment,
  ownership, key and safety controls before any actual import. US3 requires those same
  controls and its separately approved scope before any real workload operation.
- US2 and US3 preparation can proceed in parallel after the relevant US1 interfaces are
  stable; real state operations remain independently gated and serialized by state.
- Fabric pause-app reconciliation blocks only the affected deployment. If its source is
  outside this repository and separate authorization is unavailable, record the blocker
  and continue independent work without changing the app's existing state.
- T058 is the reviewed **import-only** workload apply; T059 is the required no-change
  verification afterward. The shared pilot has the same separate gate. Never treat a
  temporary local test as target-state verification.

## Parallel Examples

- After setup, T007 and T009 can develop independent read-only inventory and dependency
  discovery. Their tests and reconciliation follow their respective interfaces.
- After foundational review, T024, T025 and T026 can define separate shared roots without
  initializing backends or importing resources.
- After US1 interfaces stabilize, T050 and T060 can develop independent dashboard and
  disposable-stack tests; approval and any real deployment remain separate gates.

## Implementation Strategy

1. Complete setup and the inventory/ownership milestone, preserving the existing draft.
2. Deliver US1 as the MVP: isolated boundaries, one shared pilot and a trusted plan/apply workflow.
3. Complete US2 with the approved import-only plan and target-state no-change verification.
4. Complete US3 with separately approved create, destroy and recreate plans, then run the
   cross-cutting checks. Do not scaffold or import the remaining proposed stacks wholesale.
