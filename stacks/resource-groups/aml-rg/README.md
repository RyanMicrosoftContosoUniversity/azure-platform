# Provisional App Service plan recovery

1 App Service plan is provisionally allocated here. The inert
`..\recovery-templates\service-plans.tf.txt` template and its private inputs require
ownership, SKU and scaling, application dependencies and recreation review before adoption.
It protects the plan from destruction and does not recreate hosted applications or data.

5 Application Insights components are provisionally allocated here using the inert
`..\recovery-templates\application-insights.tf.txt` template. Review workspace lifecycle,
access and application dependencies; recreation may change connection strings.
