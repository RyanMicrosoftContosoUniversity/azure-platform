<!--
Sync Impact Report
Version change: 3.0.0 -> 4.0.0 (MAJOR: changes mandatory provider and module rules)
Modified principles: IV. Require No-Change Plans After Imports;
VII. Deploy Through Azure DevOps Pipelines;
VIII. Use AzAPI and Compatible Azure Verified Modules ->
VIII. Export Existing Resources and Use Appropriate Providers
Added principles: None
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
workloads. When vending workload landing zone subscriptions, each subscription MUST
have dedicated state that is not shared with another workload landing zone subscription;
additional states MUST be used where required to separate shared and workload lifecycles.

### II. Keep Secrets Out of Git
Secrets and credentials MUST NOT be committed to Git, including Terraform configuration,
variable files, plans, or other tracked artifacts. Secret values MUST be provided through
an approved mechanism outside the repository so source history cannot expose them.

### III. Require a Reviewed Plan Before Apply
For every pull request that changes Terraform-managed infrastructure, an Azure DevOps CI
pipeline MUST generate a saved plan for each affected stack and its explicitly identified
target environment. Each plan is a review artifact. Its review record MUST identify the
source revision, stack, environment, state, pipeline run, and plan digest. Approving the
exact current plan is also authorization to deploy that plan to that environment; it MUST
NOT authorize deployment to another environment. Feature pull requests into `develop`
MAY target production when it is the explicitly identified target environment. Feature
and release pull requests MUST identify their target environment. Following the required
reviewed merge, Azure DevOps MAY deploy the exact approved plan without a second manual
approval for that same plan; all automatic safety and integrity checks still apply.

An apply MUST use the exact approved CI-generated plan file and verify its digest and
target against the approval record. The promoted configuration MUST match the approved
revision's content. Changes to the pull request, a content mismatch, or a stale plan
invalidate approval; a new plan MUST be generated and approved before deployment. Plan
files MUST be stored as access-controlled artifacts and MUST NOT be committed to Git,
because they may contain sensitive values.

### IV. Require No-Change Plans After Imports
Existing resources MUST be adopted using a reviewed import-only plan that proposes no
Azure resource changes. After importing them into Terraform state, a plan MUST report no
changes before the import work is considered complete or any subsequent apply is
permitted. This confirms that configuration and state agree before further changes proceed.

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
accordance with Principle III. Pipeline identities authenticating to Azure MUST use managed
identity or OpenID Connect and, except as specified below, MUST have only the permissions
required for their tasks. Untrusted pull request code MUST NOT receive deployment-capable
credentials. This provides a consistent, auditable deployment path.

For the Terraform foundation feature in `RyanMicrosoftContosoUniversity/azure-platform`
only, the existing `fabric-sc` service connection in the Azure DevOps `Fabric` project MAY
be used despite its existing subscription-level Contributor and RBAC Administrator roles.
This exception does not authorize adding or expanding permissions, applies to no other
service connection or feature, and does not waive any other principle or deployment gate.
Pipelines MUST prefer built-in Azure DevOps controls over custom automation when those
controls satisfy the required review, authorization and integrity gates.

### VIII. Export Existing Resources and Use Appropriate Providers
Adoption of existing Azure resources MUST start with Azure Export for Terraform
(`aztfexport`) in `--hcl-only` mode in an isolated directory. If the tool cannot export a
required resource, the reason and an alternative configuration MUST be documented and
reviewed. Generated configuration MUST be reviewed and sanitized before it is committed;
secrets MUST remain outside Git. Where an approved backend exists, adoption MUST reuse it
without modifying unrelated existing states.

Exported resources SHOULD use the AzureRM provider for consistency; use of another provider
MUST be justified and reviewed. AzAPI MAY be used when AzureRM does not support a required
resource or to maintain existing AzAPI configurations. Direct
generated resources MAY be retained for adoption even when Azure Verified Modules support
them. Other configurations MUST use Azure Verified Modules when they support the required
resources and meet lifecycle requirements; otherwise, direct resources MAY be used.
Module provider dependencies MUST be checked before adoption. The Terraform Azure Storage
backend is separate from the AzureRM resource provider.

### IX. Govern Subscription Vending
When subscription vending is used, each request MUST be traceable, validated, and approved
before it initiates provisioning. Each requested subscription MUST have a dedicated,
version-controlled parameter file reviewed through the pull request workflow; that file
MUST NOT contain secrets. Pull request validation MUST check the parameters before merge.
The Azure DevOps deployment pipeline MUST configure the approved subscription's ownership,
management group placement, governance, budget, and networking as applicable to the
request before handoff. This standardizes provisioning without changing existing resources
or authorizing new subscriptions by itself.

## Terraform State and Resource Lifecycle

Terraform state ownership MUST make the distinction between shared infrastructure and
disposable workloads explicit. A workload teardown MUST be limited to resources owned
by that workload's state, and MUST preserve all protected shared resources named in
Principle V.

## Change Workflow and Verification

Changes MUST be planned and reviewed before applying. Following an import of existing
resources, the required no-change plan MUST be recorded as verification. If a reviewed
plan no longer matches the intended change, it MUST be regenerated and reviewed before
apply. Subscription vending guidance is informed by the [Azure Architecture Center
implementation guidance](https://learn.microsoft.com/en-us/azure/architecture/landing-zones/subscription-vending).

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

**Version**: 4.0.0 | **Ratified**: TODO(RATIFICATION_DATE): original adoption date unknown | **Last Amended**: 2026-12-30
