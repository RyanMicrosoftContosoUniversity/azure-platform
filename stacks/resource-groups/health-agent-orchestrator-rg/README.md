# Provisional identity recovery

7 user-assigned identities are provisionally allocated to this stack. The shared inert
`..\recovery-templates\user-assigned-identities.tf.txt` template and its private inputs
require ownership, dependency and recreation review before adoption. Recreating an identity
changes its principal and client IDs; restore role assignments and consumers using the new
IDs. Five identities in service-managed groups remain on hold and are not included here.

One App Service plan is also provisionally allocated here. The inert
`..\recovery-templates\service-plans.tf.txt` template and private inputs require
ownership, SKU and scaling, application dependencies and recreation review before adoption.

1 Application Insights component is provisionally allocated here using the inert
`..\recovery-templates\application-insights.tf.txt` template. Review workspace lifecycle,
access and application dependencies; recreation may change connection strings.
