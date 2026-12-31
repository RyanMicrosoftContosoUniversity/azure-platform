# Provisional identity recovery

1 user-assigned identity is provisionally allocated to this stack. The shared inert
`..\recovery-templates\user-assigned-identities.tf.txt` template and its private inputs
require ownership, dependency and recreation review before adoption. Recreating an identity
changes its principal and client IDs; restore role assignments and consumers using the new
IDs. Five identities in service-managed groups remain on hold and are not included here.

One public IP is provisionally allocated here. The inert
`..\recovery-templates\public-ips.tf.txt` template requires ownership, DNS, allowlist and
dependency review. Recreating it does not guarantee the same address.
