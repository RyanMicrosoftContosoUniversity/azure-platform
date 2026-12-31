# Provisional App Service plan recovery

3 App Service plans are provisionally allocated here. The inert
`..\recovery-templates\service-plans.tf.txt` template and its private inputs require
ownership, SKU and scaling, application dependencies and recreation review before adoption.
It protects the plan from destruction and does not recreate hosted applications or data.

Three public IPs are also provisionally allocated here using the inert
`..\recovery-templates\public-ips.tf.txt` template. Recreating them does not guarantee
the same addresses; review DNS, allowlists and dependencies before adoption.

2 Application Insights components are provisionally allocated here using the inert
`..\recovery-templates\application-insights.tf.txt` template. Review workspace lifecycle,
access and application dependencies; recreation may change connection strings.

1 private endpoint is provisionally allocated here using the inert
`..\recovery-templates\private-endpoints.tf.txt` template. Review subnet, target and
shared DNS ownership; deleting an endpoint can affect shared DNS, and recreation may
assign different private addresses.
