# Validation Guide: Terraform Foundation

## 2026-12-31 Local Validation Record

- Terraform 1.13.4 formatting and backend-free validation passed for every current stack root.
- The repository sensitive-content check passed for tracked files.
- Targeted Pester coverage passed: 9 protected-deployment tests, 12 state-ownership tests,
  and 11 workload plan-safety tests.
- Azure DevOps pipeline 41 was created as a disabled deploy definition.
- Dedicated environment 11, `terraform-foundation`, was created.
- The dashboard state key `resource-groups/dashboards.tfstate` was found occupied by an
  empty serial-1 state. The owner authorized overwriting it.
- The original blob was backed up to
  `backups/resource-groups/dashboards-2026-12-31.tfstate`; source and backup were
  identical (181 bytes, SHA-256 `2fb9c4915578bddf0d59403e676243a6c83fe4bc9b8c952cb0deb6cba5c325c`)
  and the backup remains present.
- The original dashboard state key was deleted and is currently absent. No dashboard
  resource or resource group was changed.
- Dashboard adoption remains blocked on unresolved ownership, dependency, pipeline,
  effective-access and import-ledger controls.
- Protected secure files now exist in Azure DevOps for the trust policy, dashboard
  scope and private Data Factory input.
- The Data Factory dependency is
  `/subscriptions/910ebf13-1058-405d-b6cf-eda03e5288d1/resourceGroups/AFDCookBookRG/providers/Microsoft.DataFactory/factories/BicepADF`.
- The scope manifest remains incomplete and therefore planning remains blocked.
- The GitHub PR reviewer is `ryanMicrosoftTest`; the Azure DevOps environment approver is
  `admin@MngEnvMCAP372892.onmicrosoft.com`.
- On 2026-12-31 an exact HCL-only AzureRM 4.80.0 export was produced in private
  session storage for the `dashboards` resource group and dashboard
  `7618d74a-144e-4c58-a008-468223e78176`. The mapping contained exactly those two
  resources and the skipped-resource list was empty. No credentials or Terraform state
  were written. The external `BicepADF` Data Factory reference is reviewed as external
  configuration, not owned by the dashboard stack.
- A proposed inert `disposable-test` stack was added for a resource group and empty
  storage account, without a lifecycle marker. It is not approved or deployable through
  the workload pipeline.
- On 2026-12-31 the Copilot notification infrastructure was consolidated into
  `stacks/shared-observability/copilot-notifications`. The source reuses `Fabric-LAW`
  and the dedicated `rg-copilot-notify-eus` support scope. Its existing
  `external-needs-home/copilot-notifications.tfstate` key is preserved without migration
  or Azure changes. Private `terraform.tfvars` and `client-cert.pem` inputs remain local.
- On 2026-12-31 the final repository validation suite passed 297 tests, including the
  dashboard export alignment and disposable-test candidate coverage.
- Local implementation review fixes passed the complete CI and inventory Pester suite:
  262 tests passed, 0 failed.
- Backend-free Terraform formatting and validation passed for all stack roots.
- These checks validate local implementation only. They do not establish Azure effective
  access, exact-revision maintainer review, protected Azure DevOps resources, a target-state
  import, or any deployment approval.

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
   A fresh in-memory review on 2026-12-30 classified 23 non-ARM managed identities;
   none contained an exact dashboard or dashboard-group reference. Six were null resources
   and four were Purview Atlas classification REST objects. Current source inspection
   identified function deployment, app-setting cleanup and Fabric notebook operations,
   but current source does not prove which revision deployed each state or fully describe
   external effects. Ownership remains unresolved; do not treat these observations as
   authorization to import. A fresh exact-ID check of all five state documents found no
   dashboard or dashboard-group ownership, and the proposed `resource-groups/dashboards.tfstate`
   key was absent at the time of the check. These point-in-time results do not resolve
   the opaque entries or replace the required pre-import recheck.
   A later read-only review found that both capacity-pause state modification times fell
   within successful Terraform apply tasks in Azure DevOps run 1095. Its historical source
   contains the function deployment and app-setting cleanup provisioners and their scripts;
   the deploy and cleanup script hashes stored in both states match the scripts in that
   historical revision. One script uses REST, and those hash matches do not establish all
   external effects or prove the whole Terraform configuration. The cluster-start state modification time fell within a successful
   Terraform apply task in run 1126, whose historical source declares its opaque storage
   container. These timestamp and source correlations are leads, not proof that the runs
   wrote the observed state or that all external effects are understood. Nearby Purview
   pipeline runs performed backend-free Terraform validation, not a confirmed apply, so
   their source cannot establish the revision that produced that state. One prior source
   revision defines the REST classifications, function deployment and a Fabric notebook
   that writes tables, but remains only a candidate: its notebook file hash does not match
   the notebook trigger stored in state. A subsequent read-only comparison also found no
   match among 22 locally recorded revisions containing that notebook; this does not rule
   out an uncommitted or otherwise unavailable source version. The Purview state and other opaque
   identities still need version-bound evidence and owner review. The SQL MCP pipeline's
   latest observed run predates its state's last modification, so it does not establish
   the source revision responsible for the six Azure AD identities. A subsequent read-only
   query found no diagnostic settings on the account's blob service at that time; it does
   not establish whether earlier write logs exist elsewhere.
   On 2026-12-30 the owner authorized a one-time direct move of the account from
   `terraform-rg` to `terraform-foundation-rg`. Three scoped access assignments were
   recreated, and all eight container entries retained their pre-move ETags and lengths.
   The current identity can list the container. A post-move role listing confirmed an
   unconditional account-scoped Storage Blob Data Contributor assignment for the
   `fabric-sc` service principal, but its effective read/write/lease access and other
   consumers still require verification. Existing states were not modified.
5. The user confirmed ownership of the subscription's resources. Review the dashboard
   pilot's dependencies and group contents, and
   select one low-risk shared-resource pilot subject to the same ownership and state checks.
   Approve a separate isolated disposable test scope. Treat the subscription as production.
   A fresh ARM resource-group listing returned one dashboard resource. This listing alone
   does not establish complete child-resource, external-dependency or ownership coverage.
   A read-only ARM query returned inherited management-group and subscription policy
   assignments for the pilot; their effective implications still require review.
   A preliminary shared Log Analytics workspace candidate has no recorded inbound
   references in the existing dependency inventory. A read-only check of the five state
   documents found no exact managed-state match or literal resource-ID reference. This
   does not resolve opaque identities or prove complete dependency coverage, ownership,
   inherited controls or an unused key. The candidate is not approved for export or import;
   its identifying evidence remains in the private session files.
6. Treat the draft AzAPI dashboard root and its local test as historical evidence, not the
   revised pilot. The HCL-only export and isolated previews below are preparation, not
   approval to import. The dashboard layout is in Git; supply the external Data Factory
   resource ID separately and bind its value to the reviewed plan.

The current session's protected files include a reconciled map and dashboard pilot review
(`foundation-reconciliation-full-20261229-221827.json` and
`dashboard-pilot-review-20261229-221916.json`). Retain reviewed evidence in approved
protected storage before relying on it beyond this session. Unresolved entries, inherited
controls, opaque state identities and proposed keys remain review gates, not approvals.
An earlier private dependency export contains 317 candidate edges, including 107 between
different proposed stacks; 54 edges used an ancestor match rather than an exact match.
It predates the backend move and the latest subscription export, so refresh and review it
before use. It is not complete dependency discovery or evidence of exclusive ownership.
The newer private Resource Graph property scan returned 669 records with no continuation
token and produced 1,718 reference occurrences: 481 exact matches, 1,040 ancestor matches
and 197 unresolved. These can include duplicate references and use the earlier provisional
stack map; 224 occurrences lack a source or target stack. Provider-specific, data-plane,
inherited and external dependencies remain outside this scan.

The 2026-12-30 recovery-export inventory found 668 Resource Graph resources and 80 resource
groups. A private provisional mapping snapshot partitions the exporter mapping by proposed
stack and keeps shared/external groups and the backend outside workload ownership. Eight
resource-group candidates, 16 policy candidates, 21 shared workspace candidates, five
AzAPI fallback candidates, two Fabric private-link candidates and one management private-link
candidate, plus ten Fabric capacity candidates across two provisional stacks, are present as inert
`.tf.txt` files. Isolated empty-state
previews proposed corresponding creates; they do not prove recreation. The AzAPI candidates
use minimal mode and may omit required properties; seven further AzAPI mappings initially
failed and were retried separately.
Two policy assignments report being created by Azure Security Center. These previews do
not grant ownership, import or deployment approval. The subscription export, role
ownership review, unsupported-resource coverage, sanitization and private-input retention
remain incomplete; their private inputs are not yet stored durably. The temporary binary
recreation preview plans were removed after inspection.
The subscription Terrafy run reached 773 entries but exited with code 2 while generating
HCL because of a provider set-type conversion panic. It left a sensitive **local scratch
state** with 718 managed resource instances in the private session directory; this is not
the existing backend. Of 761 mapped entries, 43 were absent from that scratch state and
12 additional resources were skipped. Twenty-six of the 43 belong to managed groups.
An isolated retry of the other 17 initially generated three blocks. A further retry with
Azure AD storage authentication generated all seven previously failing storage-account
blocks without changing storage settings; versioned AzAPI retries generated three more
blocks for a Databricks workspace, a stopped SQL VM and a management private link. All
ten have private provisional stack mappings, not ownership approval. The management
private-link candidate uses the documented creation shape and a protected input; a
backend-free synthetic preview proposed one create without proving recovery. The remaining four
are SQL system master databases, which failed AzureRM import while reading an unsupported
long-term retention policy; do not adopt them as independent workload databases.
Complete, recreation-ready HCL recovery and reconciliation remain open; the original
run is not a successful subscription export.
A pinned local `tfadd` build subsequently recovered 718 minimal-mode HCL blocks from
that scratch state without changing it. The raw blocks are partitioned privately, with
managed, mixed-ownership and foundation scopes held aside. A backend-free validation of
the combined recovered HCL found 90 errors affecting 29 resources. Minimal mode can omit
recreation-critical settings; none of those raw partitions is approved for deployment.
A further local recovery produced 699 blocks retaining optional/computed values. Nineteen
generator failures were then recovered in full mode, retaining zero and default values as
well; the scratch-state hash was unchanged. All 718 blocks were repartitioned privately
with the same holds. A first validation of the 699 fuller blocks plus 19 minimal fallbacks
reported 310 errors across 67 resource blocks. Validating the final 699 fuller and 19
full-mode blocks reported 385 errors across 76 resource blocks. More complete output can
contain invalid, computed or sensitive values and is not necessarily deployable or
sufficient to recreate a service.
Among the fuller export's missing arguments, four SQL server blocks require an
administrator-password input, a runbook needs publishable content or a content link, and a
static web app's repository configuration requires a repository token. Its URL and branch
are present in the private scratch state, but that does not establish access to the source
or credentials. These inputs need independent recovery and protection; masking an export
does not reconstruct missing credentials or application code.
The runbook is in `New` state: its published-content endpoint returned not found, but a
read-only draft-content request recovered a private draft. Review that content for secrets
and preserve its unpublished lifecycle; providing it as published `content` could change
behavior. The pinned provider's draft block accepts a content-link URI, whose durable and
secure hosting has not been established.
One paused Fabric capacity exported as `F0`, which the pinned AzureRM provider rejects.
A read-only Resource Graph change record shows that capacity changed from `F32` to `F0`
on 2026-12-23. The prior SKU is a recovery lead, not authorization to create or resume it;
confirm the intended size, cost and current settings, and retain the evidence securely.
Parameterized, protected capacity templates and private input proposals have isolated
empty-state previews of nine and one creates respectively; these do not prove recreation,
restore Fabric data or establish ownership or workspace associations.
Fifteen user-assigned identities are provisionally allocated across seven workload stacks
using an inert protected template; five identities in service-managed groups remain on
hold. A backend-free combined preview proposed 15 creates; it does not demonstrate
recreation or separate-state behavior. Recreating an identity changes its principal and
client IDs, so downstream access and consumers must be reconciled against the new
identity before recovery can succeed.
Eleven App Service plans are provisionally allocated across nine workload stacks using an
inert protected template and private inputs, including observed scaling and zone settings.
A backend-free combined preview proposed 11 creates; it does not demonstrate recreation
or separate-state behavior. Four plans in pause-related scopes remain held pending external
deployment and shared-observability review.
Fifteen public IPs are provisionally allocated across seven stacks, including five in
shared networking, with inert protected templates. A backend-free combined preview
proposed 15 creates; it does not prove recreation or separate-state behavior. All observed
addresses use static allocation, but deleting and recreating a public IP resource does not
guarantee the original address. Review DNS, allowlists and other consumers.
Twenty Application Insights components are provisionally allocated across 15 workload
stacks with private workspace references and an inert protected template. A backend-free
combined preview proposed 20 creates; it does not prove recreation or separate-state
behavior. Three components linked to Fabric-LAW or pause-related scopes remain held.
Recreation can change connection strings and does not restore telemetry or workspaces.
Twenty-four private DNS zones and 25 VNet links are provisionally allocated to shared
networking, with protected candidates and explicit parent-zone dependencies. A backend-free
preview proposed 49 creates, not proof of recovery. VNet ownership and record-set coverage
remain separate review gates; zones and links alone do not restore DNS records. A read-only
record-set inventory found 24 SOA and 76 A record sets across the 24 zones. Seventy-one A
sets have creator metadata mentioning private endpoints; this is an ownership lead, not
proof, and all A records remain held pending service-lifecycle and duplicate-ownership review.
Their addresses matched private-endpoint scratch-state addresses for 75 of the 76 sets,
including four of the five without creator metadata; address matches are not ownership proof.
Fourteen private endpoints are provisionally allocated across six workload stacks using an
inert protected template; five existing-resource ownership holds remain. A backend-free
combined preview proposed 14 creates without proving recovery or separate-state behavior.
The endpoint candidates retain their observed DNS zone groups as private references. Review
subnet, connection approval, target services and shared DNS lifecycle before adoption;
deleting an endpoint can affect shared records and recreation can change private addresses.
Fifteen shared virtual networks and 37 inline subnets have protected inert candidates; three
service-managed networks remain held. A backend-free preview proposed 15 creates and
preserved the input subnet counts, but did not prove recreation. Inline subnet ownership,
dependencies, complete settings and update safety remain review gates: `prevent_destroy`
does not block an in-place subnet removal. A tested, fail-closed plan check must be enforced
before adoption.
Forty-three shared network security groups and 145 custom rules have protected inert
candidates; three service-managed groups remain held. A backend-free preview proposed 43
creates and represented the 145 explicit rules; empty rule collections remained unknown.
This did not prove recreation. Review inline and standalone rule
ownership, associations, dependencies and security changes before adoption. Preventing
group destruction alone does not prevent an in-place change to or removal of its rules.
Twenty-three smart-detector alerts are provisionally allocated across 15 workload stacks,
with three pause-related alerts held. A combined backend-free preview proposed 23 creates;
service ownership, action groups, monitored resources and separate-state dependencies
remain unverified. It did not demonstrate recreation.
Seven action groups have inert candidates across six provisional stacks; one pause-related
group remains held. A combined backend-free preview proposed seven creates, not proof of
recovery. Receiver contact details and a Logic App callback require protected durable
storage; the callback and resource ID may need replacement if the Logic App is recreated.
All private input proposals currently reside in session storage, not a durable recovery
store, and are not an approved source for deployment.
A later read-only backend metadata check found all eight entries unchanged in ETag and
length relative to the post-move baseline.
During the long export, a later Resource Graph snapshot showed 15 new and 14 previously
observed missing compute/network resources in one group. An ARM group read reported that
group as managed by a Databricks workspace. Resource Graph is not real-time, so these
differences are point-in-time leads, not proof of deletion. Reconcile this service-managed
scope and refresh inventory before adoption; do not independently claim its changing
child resources based on the export.
The latest group metadata reported 14 managed resource groups, containing 52 resources
in the earlier resource snapshot. Their groups and children are on a private hold pending
parent and service-lifecycle review; 11 parents have provisional stack matches. No
standalone group recovery candidate has been installed for those managed groups.
The role export produced 396 blocks and one failed import due to an Azure CLI credential
cache error; an isolated retry generated the missing block. The original export was not
valid Terraform because each block contained both role definition ID and name. A protected,
parameterized governance template retaining the IDs validated and its isolated empty-state
preview proposed 397 creates. The roles include four foundation-scoped assignments and
unreviewed principals and scopes; neither the private input map nor the preview is an
approved deployment or evidence that those identities can be restored.
A read-only role-definition query returned no custom roles visible at the subscription
at that time; it does not establish coverage outside that scope.
All 11 observed custom-policy and policy-set version resources were also exported in
isolated AzAPI HCL-only mode. Their raw bodies include service-generated metadata and
remain quarantined until version semantics, property completeness and privacy are reviewed.
A separate private scope-join proposed a stack for 287 exact resource scopes, seven
single-workload group scopes and 31 subscription scopes; 11 more followed a parent
resource. The remaining 61 require managed-group, resource-ownership, shared-scope or protected
foundation review. All 397 proposals remain unresolved; the join is not an ownership
determination and does not authorize role management.
The current operator could list secret metadata in `GlobalTerraformSecretsKV` without
retrieving secret values. A read-only vault metadata check reported Azure RBAC, soft delete,
90-day retention and purge protection enabled, with public network access enabled. These
checks do not prove write access, trusted consumer access or that the vault meets recovery
input requirements; none were uploaded.
The operator's ARM permission listing includes data-action patterns matching secret get and
set, but this is not a write test or proof of effective access after conditions and denies.
It also does not establish access for trusted pipeline consumers.

For the seven initially failed AzAPI mappings, the import errors reported a missing API
version. A versioned HCL-only retry generated all seven blocks with no logged import errors.
Those raw blocks remain quarantined in private session storage because exported bodies
include service-generated or potentially read-only properties. Two Fabric candidates
were derived using the documented creation shape and validated with a two-create local
preview; AzAPI embedded schema validation is unavailable for that type and was disabled.
Five other retry blocks have not been promoted. Successful generation or preview does
not establish ownership or deployability.
The four held network intent policy names use an `ADB-` prefix and occur in groups that
also contain Databricks workspaces. This is a lead, not proof of their owner or that a
workspace recreation will restore them; confirm each workspace, subnet and policy link.
The fifth held block is a Visual Studio account resource. Its exported response does not
establish how to recreate the associated service or its contents; investigate its ownership,
dependencies and supported recovery separately rather than promoting the response body.
Review the actual parent services and permissions before deciding ownership. For example,
[Azure SQL Managed Instance automatically manages its subnet network intent policy](https://learn.microsoft.com/azure/azure-sql/managed-instance/subnet-service-aided-configuration-enable),
but that behavior cannot be assumed for every network intent policy. Microsoft documents an
[ARM deployment path for Fabric workspace-level private links](https://learn.microsoft.com/fabric/security/security-workspace-level-private-links-set-up);
confirm the specific resources and workspace prerequisites rather than assuming they are
all service-managed. Neither reference proves recreation of the observed resources.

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

## Batched Subscription State Export

A later export ran in small per-resource-group batches, each with its own **local scratch
state** in private session storage. It only read from Azure. The existing backend, its
state blobs and the repository stacks were not changed, and nothing was applied.

| Measure | Result |
|---|---|
| Unique resources in local state | 3,186, across 96 state files |
| AzureRM configuration passing `terraform validate` | 48 of 82 batches; 374 errors |
| AzAPI configuration passing `terraform validate` | 3 of 14 batches; 272 errors |

Not captured, by design or because Azure did not return them:

- About 16,700 platform defaults: built-in Log Analytics tables and saved searches, Azure's
  global automation modules and unchanged PostgreSQL settings. One customized built-in
  table and the 40 changed PostgreSQL settings were captured.
- 404 machine learning job runs, which are history rather than infrastructure.
- 84 listed items that returned not found or unsupported (mostly default AI content
  policies and a retired SQL auditing API), and the SQL `master` databases.

These states are **not recovery-ready**. They contain sensitive values, exist only in the
session folder and need approved protected storage. Key Vault secret values are not
reproduced in the configuration, and data held inside resources is not covered. The
configuration still needs errors fixed, protected inputs, stack allocation, ownership
review and an isolated recreation test before any candidate is promoted.

## HCL-Only Export

An isolated private HCL-only export of the dashboard and its resource group mapped both
to AzureRM 4.80.0 resources; its skipped-resource file had no resource entries. The
raw dashboard properties include external Data Factory references and remain private.
The export-derived repository draft validates with Terraform 1.13.4. Its dashboard layout
is now in `dashboard-properties.json`, with the external Data Factory ID and name
parameterized. A local preview of this revision showed exactly two imports, no
managed-resource changes and no drift. Neither preview nor export applied changes or
initialized the existing backend. The revision, ownership and dependencies still require
review; target-state acceptance remains open.

On 2026-12-30 a complete `aztfexport resource-group` run of `dashboards` was also
performed into a new private **local test state**, not the existing backend. Terrafy
mapped and imported the resource group and dashboard, with no skipped resources. A
subsequent Terraform plan reported two managed resources, no changes and no drift; the
test state was unchanged by that check. The fresh HCL-only group export matched the earlier
export. A separate local import preview of the sanitized repository configuration showed
exactly two imports and no changes or drift.

A separate recreation preview used the Git dashboard template and the external Data Factory
ID with an empty local state and import blocks omitted. It showed two creates and no
updates or deletes. The human-readable preview is in the session's private
`dashboard-git-recreation-preview-e12786aef3384e74a8d49c9d1bb87e51` directory; its binary
plan was removed. It is not a deployable plan: the resources already exist, external Data
Factory references remain dependencies, and successful recreation was not tested. Retain
reviewed evidence in approved durable protected storage. These local tests do
not import the resources into their target state or replace the reviewed pipeline workflow.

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

`Get-FoundationExportCoverage` in `scripts/inventory/get-export-coverage.ps1` can compare
private mapping entries with generated resource block addresses and supplied skipped IDs.
Keep its inputs and detailed results private. It checks generated block presence only,
rejects ambiguous forms for manual review and never authorizes adoption. Check exporter
completion and logs separately; a successful exit or matching block does not prove a
successful import, complete properties, ownership, or recreation.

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
   reviewers and artifacts. Prefer built-in checks when they meet the contract. The two new
   validation and planning definitions have disabled queues, no runs, and no GitHub connection
   authorization. Run non-deploying validation before enabling either definition.
2. Verify a PR generates a restricted plan and rendering. Approving a plan authorizes only
   that exact plan and environment. Exercise mismatch, changed revision, stale state,
   protected-resource deletion, missing approval and an unmerged PR; each must block
   execution. Verify the approved PR merged to the required branch and its promoted tree
   matches before CD applies the same plan, without another approval for that plan.
3. After the ownership/key gates pass, configure the trusted Azure DevOps identity with
   resource read and state-container write/lease access, applying the scoped `fabric-sc`
   exception in constitution principle VII where used, and supply the external Data Factory
   ID. Review a plan for the two imports with zero Azure resource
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
- Inventory secrets and any required protected inputs with their approved storage,
  authorized readers, versions and recovery owners. The dashboard template is in Git;
  its external Data Factory reference must remain available outside workload ownership.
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
