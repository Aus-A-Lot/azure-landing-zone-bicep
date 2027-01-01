# Azure landing zone in Bicep

This is the Azure landing zone for SeaLlamas, a company I made up. It covers the management group tree, the policies that sit on top of it, central logging, a hub and spoke network, and one workload (an orders app) in dev, test and prod.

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

## Network

```mermaid
flowchart LR
    subgraph hub[Hub 10.0.0.0/22]
        reserved[Space for firewall, VPN and Bastion]
        dns[Private DNS zones]
    end
    subgraph spoke[Orders spoke, one per environment]
        app[App subnet] -->|443 only| pe[Private endpoints]
    end
    hub <-->|peering| spoke
    pe --> st[Storage]
    pe --> kv[Key Vault]
```

| Network | Range |
| --- | --- |
| Hub | `10.0.0.0/22` |
| Orders dev | `10.1.0.0/24` |
| Orders test | `10.1.1.0/24` |
| Orders prod | `10.1.2.0/24` |

Each workload gets its own block inside `10.0.0.0/8`, so nothing overlaps when a new spoke gets peered.

## What's in here

| Folder | Deploys at | What it does |
| --- | --- | --- |
| `platform/management-groups` | Management group | Builds the tree above |
| `platform/policy` | Management group | Keeps resources in approved regions, copies a missing `owner` tag from the resource group |
| `platform/logging` | Subscription | Log Analytics workspace with a daily ingestion cap |
| `platform/connectivity` | Subscription | Hub network and the private DNS zones every spoke shares |
| `modules` | Used by the others | Spoke network and private endpoint, written so any team can use them |
| `workloads/orders` | Subscription | Storage, Key Vault, a managed identity, its own spoke and access for the dev team |
| `workloads/payroll` | Subscription | Only a resource group so far. It shows where a second team would start |

## Why it's built this way

**Region policy is set to Deny.** The `effect` parameter also takes `Audit`. On a tenant that already has resources in it, I'd start with Audit, see what turns up, and switch to Deny once the list is clean. SeaLlamas starts empty, so Deny from the start doesn't break anything.

**Developers lose write access after dev.** The orders team is Contributor in dev and Reader in test and prod. It slows down a quick portal fix in prod, which is the point.

**The app has no keys to leak.** Shared key access is off on the storage account. The app signs in with a managed identity that can reach its own storage account and read secrets from its own vault.

**Storage and Key Vault have no public access.** The only way in is a private endpoint, and only the app subnet can reach those, on 443. The cost is convenience: you can't browse the data from a laptop until there's a VPN or Bastion in place.

**DNS zones live in the hub, not in each workload.** If every team made its own copy of the same private zone, they'd end up with different answers for the same kind of name. One set, owned by the network team, avoids that.

**Spokes can't talk to each other.** Peering doesn't pass traffic through the hub by itself, so dev can't reach prod even though both connect to the same hub. That holds until someone adds a firewall and routes, and then the firewall rules have to do that job.

**There's no firewall yet.** Azure Firewall bills by the hour whether or not anything uses it, which is hard to justify with one small app. Its subnet is reserved so it can go in without re-addressing. Until then the app subnet has no route out to the internet.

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

az deployment sub what-if \
  --location eastus2 \
  --template-file platform/connectivity/main.bicep \
  --parameters platform/connectivity/main.bicepparam

export ORDERS_DEVELOPERS_GROUP_ID=$(az ad group show --group sg-orders-developers --query id --output tsv)

az deployment sub what-if \
  --location eastus2 \
  --template-file workloads/orders/main.bicep \
  --parameters workloads/orders/dev.bicepparam
```

Deploy connectivity before orders, because orders connects to the hub and uses its DNS zones. If the hub is in a different subscription, set `hubSubscriptionId`. Whoever deploys orders also needs rights on the hub to add the peering and DNS links.

The group ID comes from an environment variable so it never ends up in the repo.

GitHub Actions compiles every template and parameter file on each pull request. It doesn't sign in to Azure or deploy anything.

## What's missing

- **Firewall, VPN and Bastion.** The hub has room for them, but there's no outbound filtering and no private way in for admins yet.
- **Diagnostic settings.** The workspace exists, but nothing sends logs to it yet.
- **Key Vault purge protection**, which prod should have.
- **Subscription placement.** Moving subscriptions into the right management group is still a manual step.
- **A deployment pipeline**, with OIDC sign-in, what-if on pull requests and an approval before prod.
