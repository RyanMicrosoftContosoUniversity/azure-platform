# Data Model: Terraform Foundation

## Inventory Record

- **Identity**: Azure resource ID, resource type, subscription, scope, location and name.
- **Classification**: proposed stack, external, provider-managed, protected, or pending;
  reason, source and coverage gaps. Detailed records remain outside Git.
- **Invariant**: Every discovered resource has exactly one proposed owner or an explicit
  exception/pending classification. A proposed domain is not verified ownership.

## Stack

- **Identity**: stable logical name, lifecycle, target environment and distinct proposed
  backend key. Keys are not usable until collisions and existing ownership are verified.
- **Relations**: owns zero or more verified resources and consumes approved references
  from other stacks; no resource has multiple state owners.
- **Lifecycle**: proposed -> selected or drafted -> reviewed -> eligible for adoption.
  Pending ownership cannot proceed to import or destroy; a draft is not approval.

## Dependency

- **Fields**: consuming stack, provider or external resource, reference and lifecycle
  constraint. Shared networking, DNS, Bastion, Fabric-LAW, policies, and backend remain
  protected regardless of the consuming workload.
- **Invariant**: Workload deletion never owns or changes shared dependencies.

## Pilot and Disposable Workload

- **Pilot**: the selected dashboard and its resource group, with owner, risk, references,
  existing-state findings, approved new state key and post-import verification. Selection
  does not approve adoption; Data Factory references remain outside the pilot stack.
- **Shared pilot**: one separately selected existing shared resource, its shared stack,
  verified owner, dependencies and existing-state findings, an approved new key and
  post-import verification. Selection and the decided stack map do not authorize import.
- **Disposable workload**: new test-only resources, approved owner, isolated key,
  dependencies and teardown scope. It must not include real data or shared resources.
- **Transition**: selected -> ownership, dependencies and new key verified -> import-only
  plan reviewed and approved -> import to the new target state -> no-change plan verified.
  An isolated local test does not constitute target-state import or acceptance.
- **Import verification**: a protected pending record is written before each import apply,
  linking the event to its stack, state identity and approved plan. After apply it records
  state lineage and import-state serial and links to a subsequent no-change result. Later
  applies are blocked while an import is unverified or evidence is unavailable, including
  after an interrupted run; later normal state changes do not erase a verified event.

## Protected Dashboard Input

- **Fields**: private template location, content identity, authorized consumers and
  retention arrangement. The Git-ignored local copy is not a durable pipeline source.
- **Invariant**: trusted planning and deployment use the reviewed input without committing
  resource details or exposing the template to untrusted pull request code.

## Plan Approval

- **Fields**: pipeline run, PR revision/tree, stack, environment, state identity, saved
  plan digest, rendering, reviewer, approval and artifact location.
- **Invariant**: Deployment uses the exact approved artifact for the same environment;
  source change, stale state, wrong identity, or a mismatch invalidates approval.
- **Transition**: generated -> reviewed and approved -> integrity checked -> deployed;
  invalid or stale artifacts return to generation and require fresh approval.
