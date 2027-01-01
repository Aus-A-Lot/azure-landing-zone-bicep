# Azure landing zone in Bicep

This is the Azure landing zone for SeaLlamas, a company I made up. It covers the management group tree, the policies that sit on top of it, central logging, a hub and spoke network, and one workload (an orders app) in dev, test and prod.

I wrote it the way I'd want to inherit it: small files, plain names, and one place to look for each thing. The code comes out of a private lab where I work through Azure governance. This public copy has no subscription or tenant IDs in it. It's a proof of concept: everything compiles and passes its checks, but this copy isn't deployed anywhere.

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

One hub in the middle, and a separate spoke for each environment. The spokes connect to the hub and never to each other.

```mermaid
flowchart TD
    net([Internet])
    subgraph hub["Hub 10.0.0.0/22"]
        gw[Linux gateway]
        dns[Private DNS zones]
        reserved[Reserved: firewall, VPN, Bastion]
    end
    dev["Orders dev<br/>10.1.0.0/24"]
    test["Orders test<br/>10.1.1.0/24"]
    prod["Orders prod<br/>10.1.2.0/24"]
    net ---|outbound web traffic only| gw
    hub <-->|peering| dev
    hub <-->|peering| test
    hub <-->|peering| prod
```

Every spoke looks the same inside:

```mermaid
flowchart LR
    subgraph spoke["Orders spoke"]
        app[App subnet]
        pe[Private endpoint subnet]
    end
    app -->|443| pe
    pe --> st[(Storage)]
    pe --> kv[(Key Vault)]
    app -->|80 and 443| gw[Linux gateway in the hub]
```

### Address plan

| Network | Subnet | Range | What it's for |
| --- | --- | --- | --- |
| **Hub** `10.0.0.0/22` | `AzureFirewallSubnet` | `10.0.0.0/26` | Reserved |
| | `GatewaySubnet` | `10.0.0.64/27` | Reserved for VPN |
| | `AzureBastionSubnet` | `10.0.0.128/26` | Reserved |
| | `snet-linux-gateway` | `10.0.0.192/27` | Linux gateway, at `10.0.0.196` |
| **Orders dev** `10.1.0.0/24` | `snet-app` | `10.1.0.0/26` | The app |
| | `snet-private-endpoints` | `10.1.0.64/26` | Storage and Key Vault |
| **Orders test** `10.1.1.0/24` | `snet-app` | `10.1.1.0/26` | The app |
| | `snet-private-endpoints` | `10.1.1.64/26` | Storage and Key Vault |
| **Orders prod** `10.1.2.0/24` | `snet-app` | `10.1.2.0/26` | The app |
| | `snet-private-endpoints` | `10.1.2.64/26` | Storage and Key Vault |

All spokes come out of `10.1.0.0/16`, so the next one would be `10.1.3.0/24`. The gateway accepts that whole range, which means a new spoke doesn't need a rule change. Each spoke uses half of its `/24` and keeps the rest for later, and the hub still has most of its `/22` free.

### Who can talk to what

| From | To | Allowed? | What decides it |
| --- | --- | --- | --- |
| App | Its own storage and Key Vault | Yes, on 443 | NSG on the private endpoint subnet |
| App | Internet | Yes, on 80 and 443 | Route table sends it to the gateway, which checks it |
| App | Internet, any other port | No | NSG on the gateway subnet, then nftables |
| Dev | Test or prod | No | No route between spokes, and the gateway drops private addresses |
| Hub | Storage and Key Vault | No | NSG on the private endpoint subnet |
| Internet | Anything in here | No | NSG on the gateway subnet, and public access is off |

## What's in here

| Folder | Deploys at | What it does |
| --- | --- | --- |
| `platform/management-groups` | Management group | Builds the tree above |
| `platform/policy` | Management group | Keeps resources in approved regions. Copies a missing `owner` tag from the resource group, using a custom policy |
| `platform/pipeline-identities` | Management group | The managed identities GitHub signs in with, and what each one can do |
| `platform/logging` | Subscription | Central Log Analytics workspace with a daily ingestion cap, and the activity log from every subscription |
| `platform/connectivity` | Subscription | Hub network, the Linux gateway and the private DNS zones every spoke shares |
| `modules` | Used by the others | Spoke network and private endpoint, written so any team can use them |
| `workloads/orders` | Subscription | Storage, Key Vault, a managed identity, its own spoke and access for the dev team |
| `workloads/payroll` | Subscription | Only a resource group so far. It shows where a second team would start |

## Practices

These are the rules I hold this environment to, and the ones I'd bring to a team.

| Practice | What it looks like here |
| --- | --- |
| Least privilege | Each identity gets the smallest role that does its job. The tag policy can only change tags, and dev's pipeline identity has no rights in the prod subscription |
| No stored passwords | Managed identities for the app, OIDC for the pipeline, and shared keys turned off on storage |
| Private by default | No public access to storage or Key Vault, and outbound traffic is limited to web ports |
| Policy at the top | Region and tag rules are set once at the SeaLlamas level, and everything below inherits them |
| One audit trail | Activity, Key Vault and storage logs all go to a central workspace outside the workload's subscription |
| Separate environments | Dev, test and prod each have their own network, identity and parameter file |
| Everything in code | No settings that only exist in the portal. One script deploys it, from a laptop or the pipeline |
| Small, reviewed changes | One pull request per change, saying what it does, what to watch for and what was tested |
| Known gaps are written down | See [What's missing](#whats-missing) |

## Why it's built this way

**Region policy is set to Deny.** The `effect` parameter also takes `Audit`. On a tenant that already has resources in it, I'd start with Audit, see what turns up, and switch to Deny once the list is clean. SeaLlamas starts empty, so Deny from the start doesn't break anything.

**Developers lose write access after dev.** The orders team is Contributor in dev and Reader in test and prod. It slows down a quick portal fix in prod, which is the point.

**The app has no keys to leak.** Shared key access is off on the storage account. The app signs in with a managed identity that can reach its own storage account and read secrets from its own vault.

**The pipeline has no password either.** It signs in with OIDC. GitHub gives each run a short-lived token, and Azure only accepts it from this repo and the right environment. Each environment has its own managed identity, so the dev one has no rights in the prod subscription:

| Identity | Access |
| --- | --- |
| `preview` | Read-only, for what-if on pull requests |
| `platform` | Everything under SeaLlamas, behind an approval |
| `dev`, `test`, `prod` | Its own subscription, plus just enough to connect to the hub |

I used managed identities over app registrations because they can live in Bicep with everything else, and nobody can add a password to one later. The one thing the pipeline can't do is create its own sign-in, so an admin deploys that part by hand.

**Storage and Key Vault have no public access.** The only way in is a private endpoint, and only the app subnet can reach those, on 443. The cost is convenience: you can't browse the data from a laptop until there's a VPN or Bastion in place.

**Nobody can permanently delete prod's secrets early.** Purge protection is on for the prod vault, so anything deleted can be recovered for 90 days, and no role can skip that wait. Dev and test leave it off with a 7-day window, because there it mostly gets in the way of tearing things down and rebuilding. It's a one-way switch, so turn it on deliberately.

**DNS zones live in the hub, not in each workload.** If every team made its own copy of the same private zone, they'd end up with different answers for the same kind of name. One set, owned by the network team, avoids that.

**Spokes can't talk to each other.** Dev can't reach prod even though both connect to the same hub. Peering doesn't pass traffic between spokes by itself, and the gateway drops anything headed for a private address.

**A small Linux VM stands in for Azure Firewall.** In an enterprise environment I'd use Azure Firewall. This is a proof of concept on a home lab budget, and the cheapest Azure Firewall tier lists at just under $300 a month before data. The VM is about $8, plus a disk and a public IP (US East list prices, January 2027). I already build small Linux gateways on my own network, so this is the same idea moved into Azure.

It does the same basic job. Each spoke sends its internet traffic to the hub, and the gateway lets web traffic out on 80 and 443 and drops the rest. What you give up is most of what you pay Azure Firewall for:

| | Linux gateway | Azure Firewall |
| --- | --- | --- |
| If it goes down | Spokes lose internet until it's back | Built-in high availability |
| Patching | Mine to look after | Microsoft's |
| Rules | A text file, by IP and port | Managed policy, can filter by domain name |
| Logs | On the VM | Azure Monitor, once diagnostics are on |

Swapping it later is a small change. Azure Firewall's subnet is already reserved, and the spokes only know the gateway by one address, `outboundGatewayIp`.

**Prod storage is zone-redundant, dev and test aren't.** ZRS costs more, and I don't see a reason to pay for it on data nobody would miss.

**The tag policy can only touch tags.** It needs an identity, because it changes resources instead of just checking them. Microsoft's built-in version asks for Contributor, which is a lot of access for copying a tag. If that identity were ever misused, it could change or delete almost anything. Built-in policies can't be edited, so this is my own copy of the same rule, and its identity has Tag Contributor. The cost is that I have to keep it up to date, where Microsoft would do that for theirs.

**Logs go to one place, and it isn't the workload's.** The workspace sits in the platform subscription, so an app team can't delete the record of what happened. It collects:

- The activity log from every subscription: who changed what
- Key Vault audit logs: who read or changed a secret, and who was refused
- Blob storage audit logs: who read, wrote or deleted a file

I left out performance metrics. Azure keeps those for free anyway, and they'd eat into the daily cap.

**Logs stop at 1 GB a day.** That's a cost guardrail, and it suits a small environment. The catch is that once you hit the cap you stop collecting, so a real production workspace should have a higher number and an alert before it gets there.

## Deploying it

You need Azure CLI 2.76 or later, Bicep 0.48.1 or later, and a top-level management group called `mg-seallamas` (or change `rootName`). Creating management groups and assigning policy takes high-level permissions, so use a test tenant.

Everything goes through one script. `preview` shows what would change, and `deploy` makes the change. Logging, connectivity and the workloads go to whichever subscription you're signed in to, so check that first.

```bash
az account show

# One subscription each. For a quick test they can all be the same one.
export PLATFORM_SUBSCRIPTION_ID=... DEV_SUBSCRIPTION_ID=... TEST_SUBSCRIPTION_ID=... PROD_SUBSCRIPTION_ID=...
export GATEWAY_SSH_PUBLIC_KEY="$(cat ~/.ssh/id_ed25519.pub)"
export ORDERS_DEVELOPERS_GROUP_ID=$(az ad group show --group sg-orders-developers --query id --output tsv)

./scripts/deploy.sh preview management-groups
./scripts/deploy.sh deploy management-groups
```

Then do the same for `policy`, `logging`, `connectivity` and `orders-dev`, in that order.

Orders goes last because it connects to the hub, uses its DNS zones and sends logs to the workspace. `PLATFORM_SUBSCRIPTION_ID` tells it where those are. Whoever deploys orders needs rights there to add the peering, the DNS links and the log settings.

The group ID and SSH key come from environment variables so they never end up in the repo.

GitHub Actions compiles every template and parameter file on each pull request, and checks the gateway's firewall rules for syntax errors. That check never signs in to Azure.

There's also a pipeline that previews changes on a pull request and deploys them after a merge, from dev to test to prod with approvals. It's switched off here because this repo isn't connected to a tenant. [docs/pipeline.md](docs/pipeline.md) covers how it works and how to turn it on.

## What's missing

- **VPN and Bastion.** The hub has room for them, but there's no private way in for admins yet. Until then, the gateway is managed with Azure's Run Command.
- **A second gateway.** One VM is a single point of failure. Two behind an internal load balancer would fix that.
- **Gateway and network logs.** The Linux gateway keeps its logs on the VM, and there are no virtual network flow logs yet.
- **Alerts.** The logs are collected, but nothing tells anyone when something looks wrong.
- **Subscription placement.** Moving subscriptions into the right management group is still a manual step.
- **A real pipeline run.** The pipeline is written, but it hasn't been run against Azure.
