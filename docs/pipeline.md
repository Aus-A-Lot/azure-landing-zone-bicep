# The deployment pipeline

The pipeline is written but switched off. Nothing in this repo is connected to Azure, and the preview and deploy jobs skip themselves until `AZURE_ENABLED` is set to `true`.

| When | What happens | Azure access |
| --- | --- | --- |
| Pull request | `bicep-check` compiles everything and checks the scripts | None |
| Pull request | `preview` runs what-if on each part | Read-only identity |
| Merge to main | `deploy` runs platform, then orders dev, test and prod | That environment's own identity, after approval where it's required |

## The identities

There are five user-assigned managed identities, one for each GitHub environment. They're defined in `platform/pipeline-identities`.

| Identity | What it can do | Where |
| --- | --- | --- |
| `preview` | Read, and run what-if | Everything under SeaLlamas |
| `platform` | Create and change resources and policy. Can only hand out Tag Contributor | Everything under SeaLlamas |
| `dev` | Create and change resources. Can only hand out the four roles orders uses | Dev subscription |
| `test` | Same as dev | Test subscription |
| `prod` | Same as dev | Prod subscription |

Dev, test and prod also get two small custom roles in the platform subscription. One connects a spoke to the hub, and only covers peering and private DNS. The other sends logs to the central workspace, without being able to query it.

**Why managed identities and not app registrations?** You can define them in Bicep with everything else, and nobody can add a password to one later.

**How signing in works.** GitHub gives the job a short-lived token that says which repo and which environment it's running in. Azure compares that to the federated credential on the identity, and if it matches, hands back access for a limited time. Nothing is stored, so there's nothing to leak or rotate.

The match is on this text, so each identity only works from its own environment:

```text
repo:Aus-A-Lot@62434491/azure-landing-zone-bicep@1520458669:environment:prod
```

GitHub added those ID numbers for repos created after July 15, 2026. A lot of older guides leave them out, and sign-in fails if they don't match. The error from `azure/login` shows what GitHub actually sent.

**What keeps dev out of prod is the subscription.** If all three environments share one subscription, all three identities can change everything in it.

## Turning it on

**1. Get the subscriptions ready**

Use a separate subscription each for platform, dev, test and prod, and move them under the `mg-seallamas` group.

**2. Create the identities by hand, once**

The pipeline can't create the identities it signs in with, so an admin runs this first. It needs Owner on `mg-seallamas`.

```bash
export PLATFORM_SUBSCRIPTION_ID=... DEV_SUBSCRIPTION_ID=... TEST_SUBSCRIPTION_ID=... PROD_SUBSCRIPTION_ID=...

./scripts/deploy.sh deploy management-groups
./scripts/deploy.sh preview pipeline-identities
./scripts/deploy.sh deploy pipeline-identities

az identity list \
  --subscription "$PLATFORM_SUBSCRIPTION_ID" \
  --resource-group rg-pipeline-identities-prod-eastus2-001 \
  --query "[].{name:name, clientId:clientId}" --output table
```

Later changes to the identities are made the same way. They're left out of the pipeline so a merge can't quietly give it more access.

**3. Set up the GitHub environments**

- Create `preview`, `platform`, `dev`, `test` and `prod`.
- Limit all of them except `preview` to the `main` branch. Without this, a branch could edit a workflow and deploy itself.
- Add required reviewers to `platform` and `prod`.

**4. Add the settings**

| Name | Type | Where |
| --- | --- | --- |
| `AZURE_CLIENT_ID` | Secret | Each environment, from the list above |
| `AZURE_TENANT_ID` | Secret | Repository |
| `PLATFORM_SUBSCRIPTION_ID`, `DEV_SUBSCRIPTION_ID`, `TEST_SUBSCRIPTION_ID`, `PROD_SUBSCRIPTION_ID` | Secret | Repository |
| `ORDERS_DEVELOPERS_GROUP_ID` | Secret | Repository |
| `GATEWAY_SSH_PUBLIC_KEY` | Variable | Repository |
| `AZURE_ENABLED` | Variable | Repository. Set this to `true` last |

The IDs aren't passwords. They're stored as secrets so GitHub hides them in the logs, which anyone can read on a public repo.

## Good to know

- Approval happens before a job starts, so the thing to review is the preview on the pull request.
- What-if is a prediction. It can miss things, and it can show changes that aren't real.
- The platform identity can change anything under SeaLlamas, including the other identities. That's why its environment needs an approval.
- The first run is best done by hand with `scripts/deploy.sh`, in order. Orders can't be previewed properly until the hub exists.
- A failed deployment doesn't undo what it already changed.
