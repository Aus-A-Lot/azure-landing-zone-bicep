# The deployment pipeline

The pipeline is written but switched off. Nothing in this repo is connected to Azure, and the preview and deploy jobs skip themselves until `AZURE_ENABLED` is set to `true`.

| When | What happens | Azure access |
| --- | --- | --- |
| Pull request | `bicep-check` compiles everything and checks the scripts | None |
| Pull request | `preview` runs what-if on each part | Read-only identity |
| Merge to main | `deploy` runs platform, then orders dev, test and prod | Deploy identity, after approval |

## Turning it on

**1. Create two kinds of identity in Entra ID**

| Identity | Used by | Access on the `mg-seallamas` group |
| --- | --- | --- |
| Preview | `preview` environment | Reader, plus a custom role with `Microsoft.Resources/deployments/whatIf/action` |
| Deploy | `platform`, `dev`, `test`, `prod` | Enough to create management groups, policy, role assignments and resources |

One deploy identity is the quick way. A separate one per environment is better, because then the dev identity has no rights in prod.

**2. Add a federated credential for each environment**

This is what replaces a stored password. Azure checks that the token came from this repo and this environment. Repos created after July 15, 2026 have ID numbers in the subject, so for this one it should look like:

```text
repo:Aus-A-Lot@62434491/azure-landing-zone-bicep@1520458669:environment:prod
```

A lot of older guides leave the numbers out, and sign-in fails if they don't match. The error from `azure/login` shows the subject GitHub actually sent.

**3. Set up the GitHub environments**

- Create `preview`, `platform`, `dev`, `test` and `prod`.
- Limit all of them except `preview` to the `main` branch. Without this, a branch could edit a workflow and deploy itself.
- Add required reviewers to `platform` and `prod`.

**4. Add the settings**

| Name | Type | Where |
| --- | --- | --- |
| `AZURE_CLIENT_ID` | Secret | Each environment |
| `AZURE_TENANT_ID` | Secret | Repository |
| `AZURE_SUBSCRIPTION_ID` | Secret | Repository, or each environment if they're in different subscriptions |
| `ORDERS_DEVELOPERS_GROUP_ID` | Secret | Repository |
| `GATEWAY_SSH_PUBLIC_KEY` | Variable | Repository |
| `AZURE_ENABLED` | Variable | Repository. Set this to `true` last |

The IDs aren't passwords. They're stored as secrets so GitHub hides them in the logs, which anyone can read on a public repo.

## Good to know

- Approval happens before a job starts, so the thing to review is the preview on the pull request.
- What-if is a prediction. It can miss things, and it can show changes that aren't real.
- The `preview` environment uses one subscription. If the hub and orders are split up, it needs a small change, and orders needs `hubSubscriptionId`.
- The first run is best done by hand with `scripts/deploy.sh`, in order. Orders can't be previewed properly until the hub exists.
- A failed deployment doesn't undo what it already changed.
