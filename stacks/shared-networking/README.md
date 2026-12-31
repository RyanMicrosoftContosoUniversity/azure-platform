# Shared networking root

`recovery-candidates` contains an inert AzAPI 2.14.0 private-link service candidate, not
active Terraform configuration. Its minimal-mode export may omit recreation-critical
properties. It has `prevent_destroy`; an isolated preview proposed one create but did not
demonstrate recreation. Confirm service ownership, manageability and
private inputs before promotion. Its proposed independent key is
`foundation/shared-networking.tfstate`; it is not configured or approved. Verify existing-state
ownership and key availability before backend initialization or any import. Do not manage
existing networking resources without the required review.

The candidate's private references are declared as `recovery_values`; current values
are private session artifacts, not a durable recovery store.

Two additional inert Fabric workspace private-link candidates use the documented ARM
creation properties and protected inputs; service-generated connection details were not
copied into their request bodies. AzAPI 2.14.0 has no embedded schema for this type, so
schema validation is disabled. A backend-free empty-state preview proposed two creates;
it did not call Azure's create API or prove recovery. Verify workspace and tenant settings,
private endpoints, DNS, access rules, ownership, and durable input storage before adoption.
If a Fabric workspace is recreated with a new ID, update the corresponding private input;
the exported ID alone does not recreate or identify a replacement workspace.

An inert management private-link candidate uses the [documented ARM creation shape](https://learn.microsoft.com/azure/templates/microsoft.authorization/2020-05-01/resourcemanagementprivatelinks)
and protected inputs. AzureRM import could not decode the existing resource's response; a
versioned AzAPI export generated its candidate. A backend-free synthetic preview proposed
one create, but did not call Azure's create API or prove recovery. Review ownership,
private endpoints, DNS and access dependencies, and retain its inputs in approved durable
storage before adoption.

Five public IP resources are provisionally allocated to shared networking using an inert,
protected template and private inputs. Recreating a public IP resource does not guarantee
the same address; inventory DNS, firewall allowlists and other dependencies before adoption.

Twenty-four private DNS zones and 25 virtual-network links have inert protected candidates;
each link references its parent zone. A backend-free empty-state preview proposed 49
creates without proving recovery. VNet references remain private external dependencies.
Zone and link resources alone do not restore record sets; review record ownership,
service-managed records and complete DNS recovery before adopting these candidates.

Fifteen virtual networks and 37 inline subnets have inert protected candidates; three
service-managed networks remain held. An isolated empty-state preview proposed 15 creates,
not an import or a recovery test. Subnet references and settings remain private. Before
adoption, verify subnet ownership, dependencies and complete settings, and implement and
test a fail-closed plan check that blocks subnet removals or replacements and other
destructive shared-network changes. `prevent_destroy` on a virtual network does not block
an in-place update that removes an inline subnet. Do not activate these candidates until
the check is enforced by the trusted deployment path and the protected inputs are durable.

Forty-three network security groups and their 145 custom rules have inert candidates;
three service-managed groups remain held. An isolated preview proposed 43 creates with
the 145 explicit rules and matched their populated input fields; the provider left empty
rule collections unknown until creation.
It did not demonstrate recreation. Rule and association ownership, rule ordering,
dependencies, and private inputs require review before adoption. Inline rule updates can
weaken or remove protections without destroying the group, so `prevent_destroy` is not a
rule-change safeguard. Require and test appropriate fail-closed plan checks in the trusted
deployment path before activating these candidates; never mix inline and independently
managed rules for the same group.
