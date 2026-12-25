# How GitHub reaches the database

The database firewall stays closed to GitHub. Each run opens it for its own address and closes it at the end.

| Step | What happens |
|---|---|
| 1 | The workflow signs in to Azure with a short-lived token from GitHub, so no Azure password is stored |
| 2 | `setup/runner_firewall.sh open` adds a firewall rule for one address |
| 3 | Python connects with the `bike_loader` database user |
| 4 | `setup/runner_firewall.sh close` removes the rule, also when the run fails |

## Why not only "Allow Azure services"

GitHub-hosted machines are not always in Azure. On 2026-12-25 one run of this repository was in Azure and another was in AWS, and the firewall refused the second. The option stays on because the Power BI service needs it.

## Setup

1. Run `setup/github_access.sh` once in Azure Cloud Shell (Bash).
2. Save the three values it prints as the repository secrets `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` and `AZURE_SUBSCRIPTION_ID`.

The identity can only read, add and remove firewall rules of this one server, and only workflows on `main` can use it.
