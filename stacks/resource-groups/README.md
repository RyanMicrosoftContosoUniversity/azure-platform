# Workload recovery candidates

Files under `recovery-candidates` are exported, inert HCL review material, not active
Terraform roots or import approval. Confirm ownership, service management, dependencies
and an unused state key before promoting any candidate. An exported resource group can
contain shared or external resources; group deletion requires a separate contents and
dependency check. The state backend and its resource groups remain protected.

AzAPI 2.14.0 fallback candidates were exported in minimal mode and may lack properties
needed for recreation. They use `azapi-inputs.tf.txt` for private references; their current
values are private session artifacts, not durable recovery inputs. AzureRM group and AzAPI
candidates were previewed in isolated empty states. Preview plans are not deployable and
do not establish successful recreation.

Twenty-three smart-detector alert rules are provisionally allocated to the stacks below
using `recovery-templates\smart-detector-alerts.tf.txt` and protected inputs. A combined
backend-free preview proposed 23 creates, not proof of recovery or separate-state behavior.
Three pause-related alerts remain held. Verify alert service ownership, action groups,
scoped resources and dependencies before adoption; the current private inputs are not
durably stored.

| Stack | Alerts |
| --- | ---: |
| `afdcookbookrg` | 2 |
| `amc-fabric-data-agent-rg` | 1 |
| `aml-rg` | 8 |
| `azhttopfunctiontestexamp` | 1 |
| `budgeting_rg` | 1 |
| `fcsps-dev-westus-rg` | 1 |
| `governance-rg` | 1 |
| `health-agent-orchestrator-rg` | 1 |
| `multi-llm-chatbot-rg` | 1 |
| `rag-app-example-rg` | 1 |
| `rg-ailz-spoke-dev-eus2` | 1 |
| `rg-llmops-dev` | 1 |
| `rg-sledcrud-dev` | 1 |
| `rheusfunctionapptest` | 1 |
| `theusdurablefunc` | 1 |

Seven action groups are provisionally allocated to `afdcookbookrg` (1), `aks-rg` (1),
`budgeting_rg` (2), `rg-llmops-dev` (1), `rharrington-rg` (1), and
`sftp-fabric-app-rg-dev` (1). One pause-related group remains held. The inert
`recovery-templates\action-groups.tf.txt` template has an isolated preview of seven
creates, not proof of recovery. Receiver contact details and a Logic App callback are
sensitive private inputs; durable storage, receiver validity and dependent alert recovery
are unverified. A recreated Logic App may require a new callback and resource ID.
