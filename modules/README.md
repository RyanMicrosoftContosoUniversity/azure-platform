# Cross-stack references

Modules are reusable configuration, not state boundaries. Each managed resource has one
verified owning stack. Workloads consume shared resources through approved, read-only
identifiers or inputs and must not declare ownership of shared networking, DNS, Bastion,
Fabric-LAW, policies or the state backend.

Record each dependency's consuming stack, provider or external resource, reference and
lifecycle constraint in protected review evidence. An inventory reference or ancestor match
is only a clue, not proof of ownership or permission to delete. Resolve unknown ownership,
external dependencies and lifecycle constraints before import or teardown. A workload
deletion must never own or change shared dependencies. Refer to the `Dependency` entity in
`specs\001-terraform-foundation\data-model.md` for the canonical fields and invariant.
