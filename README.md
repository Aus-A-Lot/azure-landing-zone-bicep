# Azure landing zone in Bicep

This is the Azure landing zone for SeaLlamas, a company I made up. It covers the management group tree, the policies that sit on top of it, central logging, and one workload (an orders app) in dev, test and prod.

I wrote it the way I'd want to inherit it: small files, plain names, and one place to look for each thing. The code comes out of a private lab where I work through Azure governance. This public copy has no subscription or tenant IDs in it.

## Management groups

```mermaid
flowchart TD
    root[SeaLlamas] --> platform[Platform]
    root --> lz[Landing zones]
    root --> sandbox[Sandbox]
    root --> decom[Decommissioned]
    platform --> mgmt[Management]
    platform --> conn[Connectivity]
    platform --> ident[Identity]
    platform --> sec[Security]
    lz --> corp[Corp]
    lz --> online[Online]
```

Corp is for internal apps, Online is for anything facing the internet. This is close to Microsoft's reference layout, and I kept it that way on purpose. The next engineer will already know where things go.

## What's in here

| Folder | Deploys at | What it does |
| --- | --- | --- |
| `platform/management-groups` | Management group | Builds the tree above |
| `platform/policy` | Management group | Keeps resources in approved regions, copies a missing `owner` tag from the resource group |
| `platform/logging` | Subscription | Log Analytics workspace with a daily ingestion cap |
| `workloads/orders` | Subscription | Storage, Key Vault, a managed identity and access for the dev team |
| `workloads/payroll` | Subscription | Only a resource group so far. It shows where a second team would start |

## Why it's built this way

**Region policy is set to Deny.** The `effect` parameter also takes `Audit`. On a tenant that already has resources in it, I'd start with Audit, see what turns up, and switch to Deny once the list is clean. SeaLlamas starts empty, so Deny from the start doesn't break anything.

**Developers lose write access after dev.** The orders team is Contributor in dev and Reader in test and prod. It slows down a quick portal fix in prod, which is the point.

**The app has no keys to leak.** Shared key access is off on the storage account. The app signs in with a managed identity that can reach its own storage account and read secrets from its own vault.

**Prod storage is zone-redundant, dev and test aren't.** ZRS costs more, and I don't see a reason to pay for it on data nobody would miss.

**The tag policy's identity has Contributor.** That's the part I like least. It's the role Microsoft's built-in policy asks for, but it's a lot of access for copying a tag. At a bigger company I'd look at a custom policy with Tag Contributor instead.

**Logs stop at 1 GB a day.** That's a cost guardrail, and it suits a small environment. The catch is that once you hit the cap you stop collecting, so a real production workspace should have a higher number and an alert before it gets there.

## Deploying it

You need the Azure CLI, Bicep 0.48.1 or later, and a top-level management group called `mg-seallamas` (or change `rootName`). Creating management groups and assigning policy takes high-level permissions, so use a test tenant.

Start with the management groups, then policy:

```bash
az deployment mg what-if \
  --management-group-id mg-seallamas \
  --location eastus2 \
  --template-file platform/management-groups/main.bicep \
  --parameters platform/management-groups/main.bicepparam
```

Read the what-if output, then swap `what-if` for `create`. Policy works the same way from `platform/policy`.

Logging and the workloads go to whichever subscription you're signed in to, so check that first with `az account show`:

```bash
az deployment sub what-if \
  --location eastus2 \
  --template-file platform/logging/main.bicep

export ORDERS_DEVELOPERS_GROUP_ID=$(az ad group show --group sg-orders-developers --query id --output tsv)

az deployment sub what-if \
  --location eastus2 \
  --template-file workloads/orders/main.bicep \
  --parameters workloads/orders/dev.bicepparam
```

The group ID comes from an environment variable so it never ends up in the repo.

GitHub Actions compiles every template and parameter file on each pull request. It doesn't sign in to Azure or deploy anything.

## What's missing

- **Networking.** There's no hub, firewall or private DNS yet. Storage and Key Vault still have public endpoints, protected by identity only. This is the biggest gap.
- **Diagnostic settings.** The workspace exists, but nothing sends logs to it yet.
- **Key Vault purge protection**, which prod should have.
- **Subscription placement.** Moving subscriptions into the right management group is still a manual step.
- **A deployment pipeline**, with OIDC sign-in, what-if on pull requests and an approval before prod.
