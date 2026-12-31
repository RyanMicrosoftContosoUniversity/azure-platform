# Governance root

`recovery-candidates\policies.tf.txt` contains 16 exported policy resources: 10 definitions,
one set and five assignments, with `prevent_destroy`. They are inert review candidates, not active
Terraform configuration. Some assignments report that Azure Security Center created them;
verify service ownership and recovery behavior before promoting any candidate. The root's
proposed independent key is
`foundation/governance.tfstate`; it is not configured or approved. Verify existing-state
ownership and key availability before backend initialization or any import. The isolated
empty-state preview showed 16 creates, not proof that recreation will succeed. It is not a
deployable plan. Do not manage existing governance resources without the required review.

The candidates use AzureRM 4.80.0; `recovery-candidates\inputs.tf.txt` declares the
`recovery_ids` input containing private identifiers removed from the generated HCL. The
current input mapping is in private session storage, not a durable recovery store. Transfer
reviewed inputs to approved protected storage and verify access before relying on recovery.
Eleven Azure Policy version resources were separately exported using AzAPI; their raw
bodies remain in private session storage pending review of service-generated metadata,
version semantics, dependencies and recreation. They are not represented by these policy
candidates. A read-only comparison found their selected rule, parameter, reference and
description fields matched the corresponding parents; this does not establish version
creation support or equivalence of all properties. Inherited controls and other governance
resources remain incomplete.

`role-assignments.tf.txt` and `role-inputs.tf.txt` provide an inert, parameterized review
template for 397 exported role assignments. The export initially failed for one assignment;
an isolated retry generated it. The original exporter output contained both role definition
ID and name, which AzureRM rejects; the template retains the ID. Its private input map
contains principal IDs, scopes and conditions, including four foundation-scoped assignments,
and remains in session storage. It is not approved for adoption or workload ownership.
An isolated empty-state preview proposed 397 creates; it was not applied and does not prove
the identities, scopes or role definitions can be recreated. Review each assignment's
ownership, service management, scope, principal recovery and least privilege before selecting
any subset; protect the backend's access independently.
Private scope-join proposals partition the inputs by candidate stack, with unresolved and
foundation scopes held separately. They do not establish that all assignments belong in
the governance state or that a group and its resources share an owner.
