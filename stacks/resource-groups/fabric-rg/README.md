# Fabric resource-group recovery candidates

The capacity template is inert (`.tf.txt`) and protects against destruction. Nine private
input records are provisionally allocated here. One paused capacity's exported `F0` SKU
is invalid for recreation; a change record suggests `F32`, which must be confirmed before
use. A backend-free empty-state preview proposed nine creates; it did not create resources
or prove recovery. Review ownership, SKU and cost, administrator access, workspace
associations, external pause automation, dependencies and durable private-input storage
before adoption. Recreating a capacity does not restore Fabric workspace data.

2 private endpoints are provisionally allocated here using the inert
`..\recovery-templates\private-endpoints.tf.txt` template. Review subnet, target and
shared DNS ownership; deleting an endpoint can affect shared DNS, and recreation may
assign different private addresses.
