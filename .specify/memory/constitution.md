<!--
Sync Impact Report
Version change: unversioned scaffold -> 1.0.0 (initial adoption)
Modified principles:
- Template principle 1 -> I. Separate Terraform State Boundaries
- Template principle 2 -> II. Keep Secrets Out of Git
- Template principle 3 -> III. Require a Reviewed Plan Before Apply
- Template principle 4 -> IV. Require No-Change Plans After Imports
- Template principle 5 -> V. Protect Shared Infrastructure from Workload Teardown
Added sections: Terraform State and Resource Lifecycle; Change Workflow and Verification
Removed sections: None
Follow-up TODOs: Confirm the original ratification date and replace TODO(RATIFICATION_DATE).
-->
# Azure Platform Constitution

## Core Principles

### I. Separate Terraform State Boundaries
Shared infrastructure and disposable workloads MUST be managed in separate Terraform
states. Workload state MUST NOT own shared infrastructure resources. This separation
limits the impact of workload changes and teardown on infrastructure used by other
workloads.

### II. Keep Secrets Out of Git
Secrets and credentials MUST NOT be committed to Git, including Terraform configuration,
variable files, plans, or other tracked artifacts. Secret values MUST be provided through
an approved mechanism outside the repository so source history cannot expose them.

### III. Require a Reviewed Plan Before Apply
Every Terraform apply MUST be preceded by review and approval of its execution plan. The
plan MUST be the one reviewed for that apply; changes that alter the plan require another
review. This makes infrastructure changes and their impact visible before execution.

### IV. Require No-Change Plans After Imports
After importing existing resources into Terraform state, a plan MUST report no changes
before the import work is considered complete or an apply is permitted. This confirms
that configuration and state agree before further changes proceed.

### V. Protect Shared Infrastructure from Workload Teardown
Workload teardown MUST NOT destroy shared networking, DNS, Bastion, Fabric-LAW, policies,
or the Terraform state backend. These resources are outside disposable workload
lifecycle boundaries and must remain available to other workloads and operators.

## Terraform State and Resource Lifecycle

Terraform state ownership MUST make the distinction between shared infrastructure and
disposable workloads explicit. A workload teardown MUST be limited to resources owned
by that workload's state, and MUST preserve all protected shared resources named in
Principle V.

## Change Workflow and Verification

Changes MUST be planned and reviewed before applying. Following an import of existing
resources, the required no-change plan MUST be recorded as verification. If a reviewed
plan no longer matches the intended change, it MUST be regenerated and reviewed before
apply.

## Governance

This constitution governs Terraform state, secret handling, and infrastructure lifecycle
changes in this project. Contributors and reviewers MUST check proposed changes against
these principles before apply. A change that violates a principle MUST be corrected before
it is applied; protected shared infrastructure MUST NOT be destroyed as part of workload
teardown.

Amendments require a documented rationale and review by project maintainers before
adoption. Versioning follows semantic versioning: MAJOR for backward-incompatible
governance changes, MINOR for new principles or materially expanded requirements, and
PATCH for clarifications and non-semantic refinements. Compliance MUST be reviewed for
each Terraform change, and the reviewed-plan and post-import no-change requirements MUST
be verified before apply.

**Version**: 1.0.0 | **Ratified**: TODO(RATIFICATION_DATE): original adoption date unknown | **Last Amended**: 2026-12-29
