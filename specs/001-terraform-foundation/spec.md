# Feature Specification: Terraform Foundation

**Feature Branch**: Not created (workspace is not a Git repository)

**Created**: 2026-12-29

**Status**: Draft

**Input**: User description: "Build the Terraform foundation for managing Azure infrastructure in separate stacks. Make it possible to import one low-risk pilot workload without changing it and to destroy and recreate a disposable workload without affecting shared infrastructure"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Separate Shared and Workload Lifecycles (Priority: P1)

As a platform operator, I need shared Azure infrastructure and disposable workloads to
have separate management boundaries so that routine workload changes cannot affect
services used by other workloads.

**Why this priority**: Safe lifecycle boundaries are a prerequisite for importing or
tearing down any workload.

**Independent Test**: Review the ownership inventory and the planned actions for a
workload-only change. Confirm each resource has one lifecycle owner and shared resources
are outside the workload's change set.

**Acceptance Scenarios**:

1. **Given** shared infrastructure and a disposable workload are in scope, **When** the
   foundation is prepared, **Then** each resource has an explicit shared or workload
   lifecycle owner and the two owners are managed independently.
2. **Given** a workload-only change is planned, **When** an operator reviews its planned
   actions, **Then** no shared infrastructure resource is included for change or deletion.
3. **Given** an apply is proposed, **When** it is approved for execution, **Then** it uses
   the exact reviewed plan and any changed plan is reviewed again.
4. **Given** a change requires a secret or credential, **When** the change is prepared,
   **Then** the secret is not present in Git or any Git-tracked artifact.
5. **Given** the foundation is configured for state storage, **When** it is initialized,
   **Then** it reuses the existing Azure Storage account `terraformsaeheus2` in
   `terraform-rg` and the `tf-state-container` blob container without provisioning
   another backend or modifying existing state.

---

### User Story 2 - Import a Pilot Without Changes (Priority: P1)

As a platform operator, I need to bring one existing low-risk pilot workload under
management without altering its Azure resources so that the foundation can be validated
against a real workload safely.

**Why this priority**: A no-change pilot proves the ownership boundary before broader
workload adoption.

**Independent Test**: Import the selected pilot and review the resulting plan. Confirm it
proposes zero creates, updates, or deletes for the pilot before any apply is permitted.

**Acceptance Scenarios**:

1. **Given** an existing low-risk pilot and its resource inventory are selected, **When**
   the pilot is imported into its workload boundary, **Then** its Azure resources are not
   created, replaced, updated, or deleted.
2. **Given** the import is complete, **When** the verification plan is reviewed, **Then**
   it reports no changes for the pilot and no apply is allowed if the plan proposes any.

---

### User Story 3 - Recreate a Disposable Workload Safely (Priority: P2)

As a platform operator, I need to destroy and recreate a disposable workload without
affecting shared infrastructure so that workload lifecycle operations remain contained.

**Why this priority**: Recreating a disposable workload demonstrates that state and
resource ownership boundaries work in both directions, beyond a no-change import.

**Independent Test**: Review and execute a teardown and recreation cycle for a disposable
workload; verify the workload is restored and protected shared resources are unchanged.

**Acceptance Scenarios**:

1. **Given** a disposable workload and its shared dependencies are managed separately,
   **When** the workload teardown is planned, **Then** only workload-owned resources are
   eligible for deletion and no protected shared resource is included.
2. **Given** the disposable workload is torn down, **When** it is recreated, **Then** the
   workload is available again and shared infrastructure remains unchanged.

### Edge Cases

- If a post-import plan proposes any pilot resource change, the import is not complete and
  no apply proceeds until the discrepancy is resolved and a no-change plan is obtained.
- If workload teardown includes a shared resource, networking, DNS, Bastion, Fabric-LAW,
  policies, or the state backend, the teardown must be stopped before execution.
- If a workload depends on shared infrastructure, that dependency remains owned by the
  shared boundary and is not included in workload import, deletion, or recreation.
- If a required secret would be stored in a Git-tracked file, the change must be blocked
  until the secret is supplied through an approved out-of-repository mechanism.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The foundation MUST manage shared infrastructure and disposable workloads
  in separate Terraform states (stacks) with independent lifecycle boundaries.
- **FR-002**: Every in-scope resource MUST have one explicit lifecycle owner; a workload
  boundary MUST NOT own shared infrastructure resources.
- **FR-003**: The foundation MUST support importing one selected low-risk existing pilot
  workload without creating, replacing, updating, or deleting its Azure resources.
- **FR-004**: After pilot import, a verification plan MUST report zero proposed changes
  before the import is accepted or any apply is allowed.
- **FR-005**: A disposable workload MUST be destroyable and recreatable without changing
  shared infrastructure.
- **FR-006**: Workload teardown MUST NOT destroy shared networking, DNS, Bastion,
  Fabric-LAW, policies, or the state backend.
- **FR-007**: Every apply MUST use a plan that was reviewed and approved for that apply;
  any change to the plan requires another review.
- **FR-008**: Secrets and credentials MUST NOT be committed to Git or stored in
  Git-tracked artifacts.
- **FR-009**: The foundation MUST reuse the existing Azure Storage account
  `terraformsaeheus2` in resource group `terraform-rg` and blob container
  `tf-state-container` as its Terraform backend. It MUST NOT provision another backend
  or migrate, overwrite, or otherwise modify existing state.

### Key Entities *(include if data involved)*

- **Resource inventory**: The set of Azure resources in scope, with each resource's
  lifecycle owner and shared-workload dependencies.
- **Shared infrastructure**: Resources used across workloads and protected from
  workload-level changes and teardown.
- **Disposable workload**: A workload whose resources may be independently destroyed
  and recreated without changing shared infrastructure.
- **Pilot workload**: The single selected, existing low-risk workload used to verify
  import and no-change behavior.
- **Reviewed plan**: The proposed infrastructure actions reviewed before an apply.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of in-scope resources in the pilot inventory have exactly one
  documented lifecycle owner before workload changes are applied.
- **SC-002**: One existing low-risk pilot workload is imported with zero proposed creates,
  updates, or deletes in its verification plan.
- **SC-003**: One disposable workload completes a destroy-and-recreate cycle with zero
  changes or deletions to protected shared resources.
- **SC-004**: 100% of applies use a reviewed plan, and zero secrets or credentials are
  present in Git-tracked artifacts.
- **SC-005**: Before execution, an operator can distinguish workload-owned actions from
  shared-resource actions by reviewing resource ownership and the planned actions.

## Assumptions

- The operator has access to an Azure environment and the permissions required to manage
  the selected resources.
- A platform owner selects the low-risk pilot and supplies an accurate inventory of its
  resources and shared dependencies.
- Existing shared infrastructure remains outside the pilot workload's lifecycle boundary.
- The first release supports one pilot workload; onboarding the remaining workload
  portfolio is outside this feature's scope.
- The specified existing state backend is available for use; backend migration and
  changes to existing state are outside this feature's scope.
