<!--
Sync Impact Report
Version change: 1.2.0 -> 1.3.0 (MINOR: added Azure DevOps deployment requirement)
Modified principles: None
Added principles: VII. Deploy Through Azure DevOps Pipelines
Added sections: None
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
Every pull request that changes Terraform-managed infrastructure MUST produce a saved
plan file for its explicitly identified target environment. This plan is the review
artifact. Approving the exact current plan is also authorization to deploy that plan to
that environment; it MUST NOT authorize deployment to another environment. Feature pull
requests into `develop` MUST target only the development environment. Release pull
requests MUST identify their release target environment.

An apply MUST use the exact approved plan file. Changes to the pull request or a stale
plan invalidate approval; a new plan MUST be generated and approved before deployment.
Plan files MUST be stored as access-controlled artifacts and MUST NOT be committed to
Git, because they may contain sensitive values.

### IV. Require No-Change Plans After Imports
After importing existing resources into Terraform state, a plan MUST report no changes
before the import work is considered complete or an apply is permitted. This confirms
that configuration and state agree before further changes proceed.

### V. Protect Shared Infrastructure from Workload Teardown
Workload teardown MUST NOT destroy shared networking, DNS, Bastion, Fabric-LAW, policies,
or the Terraform state backend. These resources are outside disposable workload
lifecycle boundaries and must remain available to other workloads and operators.

### VI. GitFlow Branching and Promotion
Feature work MUST branch from `develop` using `feature/*` and merge into `develop`
through a reviewed pull request. Release candidates MUST branch from `develop` using
`release/*` and pass validation before promotion to `main`. Hotfixes MUST branch from
`main` using `hotfix/*`, then be merged into `main` and propagated to `develop` and any
active release branch so the fix is not lost.

### VII. Deploy Through Azure DevOps Pipelines
All deployments MUST be executed by Azure DevOps pipelines; manual or local deployment
and deployment through other systems MUST NOT be used. Pipelines executing Terraform
applies MUST deploy the exact approved plan for the approved target environment, in
accordance with Principle III. This provides a consistent, auditable deployment path.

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

**Version**: 1.3.0 | **Ratified**: TODO(RATIFICATION_DATE): original adoption date unknown | **Last Amended**: 2026-12-29
