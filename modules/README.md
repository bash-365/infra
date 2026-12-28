# modules

One directory per capability, one implementation per provider: `modules/<capability>/<provider>`. A root picks the provider by which implementation it calls, and the capability's interface stays the same (constitution § 32.2). Only Azure implementations exist; Google Cloud and AWS are written when a workload needs them.

## static-site

A static site, with an optional API, that a repository deploys into.

| Input | Every provider | Meaning |
| --- | --- | --- |
| `name` | yes | The site's short name |
| `env` | yes | `dev` or `prod` |
| `tier` | yes | `free` or `standard` |
| `tags` | yes | Must carry `project`, `env`, `managed-by`, `source` |
| `preview_environments_enabled` | yes | Whether staging and preview environments exist |
| `resource_group_name`, `location` | Azure | Where it is placed |

| Output | Meaning |
| --- | --- |
| `id`, `name` | The resource |
| `default_hostname` | The hostname the provider assigned |

The content, and the settings the site runs with, are the deploying repository's, never the module's. `azure/` is Azure Static Web Apps.

## github-oidc

An identity a GitHub Actions workflow signs in as, with no stored secret.

| Input | Meaning |
| --- | --- |
| `display_name` | The identity's name |
| `credentials` | The GitHub `sub` claims it trusts, by credential name |

| Output | Meaning |
| --- | --- |
| `client_id` | What a workflow signs in with |
| `principal_id` | What a role assignment names |
| `subjects` | The trusted subjects, by credential name |

The caller grants roles. `azure/` is an Entra app registration, its service principal and federated credentials.
