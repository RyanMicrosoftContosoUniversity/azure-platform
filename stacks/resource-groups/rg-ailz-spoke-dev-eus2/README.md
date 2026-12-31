# Provisional identity recovery

3 user-assigned identities are provisionally allocated to this stack. The shared inert
`..\recovery-templates\user-assigned-identities.tf.txt` template and its private inputs
require ownership, dependency and recreation review before adoption. Recreating an identity
changes its principal and client IDs; restore role assignments and consumers using the new
IDs. Five identities in service-managed groups remain on hold and are not included here.

1 Application Insights component is provisionally allocated here using the inert
`..\recovery-templates\application-insights.tf.txt` template. Review workspace lifecycle,
access and application dependencies; recreation may change connection strings.

2 private endpoints are provisionally allocated here using the inert
`..\recovery-templates\private-endpoints.tf.txt` template. Review subnet, target and
shared DNS ownership; deleting an endpoint can affect shared DNS, and recreation may
assign different private addresses.
