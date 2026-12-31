# my-first-static-web-app

Disposable workload: one resource group holding one Free-tier static web app. Run it with
[`pipelines\workload-lifecycle.yml`](../../../pipelines/README.md#workload-lifecycle-pipeline),
using workload `my-first-static-web-app`.

## Restoring content after `create`

Terraform does not manage the GitHub link or the site content. The source is in the private
repository `ryanMicrosoftTest/my-first-static-web-app`.

1. Get the new deployment token with `az staticwebapp secrets list -n my-first-static-web-app
   -g my-first-static-web-app`. Do not commit or share it.
2. Replace the value of the `AZURE_STATIC_WEB_APPS_API_TOKEN_...` repository secret used by
   the workflow in `.github/workflows`.
3. Run that workflow again (or push a commit to `main`).

The plan artifact can contain the app's deployment token.
