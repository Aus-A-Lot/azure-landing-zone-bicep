targetScope = 'managementGroup'

// The identities GitHub Actions signs in with. None of them has a password.
// An admin deploys this once by hand, because a pipeline can't create its own sign-in.

@description('Azure region for the identities.')
param location string

@description('Subscription for shared platform resources. The hub and these identities live here.')
param platformSubscriptionId string

@description('Subscription for dev workloads.')
param devSubscriptionId string

@description('Subscription for test workloads.')
param testSubscriptionId string

@description('Subscription for prod workloads.')
param prodSubscriptionId string

@description('The repo as GitHub writes it in a sign-in token: owner@owner-id/repo@repo-id.')
param githubRepo string

var tags = {
  environment: 'prod'
  workload: 'pipeline'
  owner: 'platform-team'
  managedBy: 'bicep'
}

// One identity per GitHub environment, with the same names.
var identityNames = [
  'preview'
  'platform'
  'dev'
  'test'
  'prod'
]

var workloads = [
  { name: 'dev', subscriptionId: devSubscriptionId }
  { name: 'test', subscriptionId: testSubscriptionId }
  { name: 'prod', subscriptionId: prodSubscriptionId }
]

// Position of the first workload in identityNames.
var firstWorkload = 2

// Built-in role IDs. These are the same in every Azure tenant.
var roles = {
  reader: 'acdd72a7-3385-48ef-bd42-f606fba81ae7'
  contributor: 'b24988ac-6180-42a0-ab88-20f7382dd24c'
  policyContributor: '36243c78-bf99-498c-9df9-86d9f8d28608'
  tagContributor: '4a9ae827-6dc8-4573-8ac7-8239d42aa03f'
  accessAdministrator: 'f58310d9-a9f6-439a-9e8d-f62e7b41a168'
  blobDataContributor: 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
  keyVaultSecretsUser: '4633458b-17de-408a-b874-0445c86b69e6'
}

var identityRgName = 'rg-pipeline-identities-prod-${location}-001'

module identityRg './modules/resource-group.bicep' = {
  scope: subscription(platformSubscriptionId)
  params: {
    resourceGroupName: identityRgName
    location: location
    tags: tags
  }
}

module identities './modules/identity.bicep' = [for name in identityNames: {
  scope: resourceGroup(platformSubscriptionId, identityRgName)
  params: {
    identityName: 'id-pipeline-${name}-${location}-001'
    location: location
    githubRepo: githubRepo
    githubEnvironment: name
    tags: tags
  }
  dependsOn: [
    identityRg
  ]
}]

// Preview: read everything, change nothing

resource whatIfRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' = {
  name: guid(managementGroup().id, 'what-if-runner')
  properties: {
    roleName: 'SeaLlamas what-if runner'
    description: 'Run what-if previews. Goes with Reader, which does not include this.'
    type: 'CustomRole'
    permissions: [
      {
        actions: [
          'Microsoft.Resources/deployments/whatIf/action'
        ]
      }
    ]
    assignableScopes: [
      managementGroup().id
    ]
  }
}

module previewReader './modules/group-role.bicep' = {
  params: {
    principalId: identities[0].outputs.principalId
    roleDefinitionId: tenantResourceId('Microsoft.Authorization/roleDefinitions', roles.reader)
  }
}

module previewWhatIf './modules/group-role.bicep' = {
  params: {
    principalId: identities[0].outputs.principalId
    roleDefinitionId: whatIfRole.id
  }
}

// Platform: the powerful one, so it needs an approval in GitHub

module platformContributor './modules/group-role.bicep' = {
  params: {
    principalId: identities[1].outputs.principalId
    roleDefinitionId: tenantResourceId('Microsoft.Authorization/roleDefinitions', roles.contributor)
  }
}

module platformPolicy './modules/group-role.bicep' = {
  params: {
    principalId: identities[1].outputs.principalId
    roleDefinitionId: tenantResourceId('Microsoft.Authorization/roleDefinitions', roles.policyContributor)
  }
}

// The tag policy's own identity needs Tag Contributor, so that's the only role this one can hand out.
module platformAccess './modules/group-role.bicep' = {
  params: {
    principalId: identities[1].outputs.principalId
    roleDefinitionId: tenantResourceId('Microsoft.Authorization/roleDefinitions', roles.accessAdministrator)
    assignableRoleIds: [
      roles.tagContributor
    ]
  }
}

// Dev, test and prod: each one only gets its own subscription

module workloadContributor './modules/subscription-role.bicep' = [for (workload, i) in workloads: {
  scope: subscription(workload.subscriptionId)
  params: {
    principalId: identities[firstWorkload + i].outputs.principalId
    roleDefinitionId: tenantResourceId('Microsoft.Authorization/roleDefinitions', roles.contributor)
  }
}]

// The orders template assigns these four roles. Anything else, Owner included, is refused.
module workloadAccess './modules/subscription-role.bicep' = [for (workload, i) in workloads: {
  scope: subscription(workload.subscriptionId)
  params: {
    principalId: identities[firstWorkload + i].outputs.principalId
    roleDefinitionId: tenantResourceId('Microsoft.Authorization/roleDefinitions', roles.accessAdministrator)
    assignableRoleIds: [
      roles.reader
      roles.contributor
      roles.blobDataContributor
      roles.keyVaultSecretsUser
    ]
  }
}]

// Just enough to plug a spoke into the hub. It can't change the hub network or the gateway.
resource spokeConnectorRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' = {
  name: guid(managementGroup().id, 'spoke-connector')
  properties: {
    roleName: 'SeaLlamas spoke connector'
    description: 'Peer a spoke with the hub and use its private DNS zones.'
    type: 'CustomRole'
    permissions: [
      {
        actions: [
          'Microsoft.Network/virtualNetworks/read'
          'Microsoft.Network/virtualNetworks/peer/action'
          'Microsoft.Network/virtualNetworks/virtualNetworkPeerings/read'
          'Microsoft.Network/virtualNetworks/virtualNetworkPeerings/write'
          'Microsoft.Network/privateDnsZones/read'
          'Microsoft.Network/privateDnsZones/join/action'
          'Microsoft.Network/privateDnsZones/A/read'
          'Microsoft.Network/privateDnsZones/A/write'
          'Microsoft.Network/privateDnsZones/virtualNetworkLinks/read'
          'Microsoft.Network/privateDnsZones/virtualNetworkLinks/write'
          'Microsoft.Network/privateDnsOperationResults/read'
          'Microsoft.Network/privateDnsOperationStatuses/read'
          'Microsoft.Resources/deployments/*'
          'Microsoft.Resources/subscriptions/resourceGroups/read'
        ]
      }
    ]
    assignableScopes: [
      managementGroup().id
    ]
  }
}

// Lets a workload point its logs at the central workspace. It can't read what's in there.
// sharedKeys is what Azure checks before it lets a resource send logs to a workspace.
resource logSenderRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' = {
  name: guid(managementGroup().id, 'log-sender')
  properties: {
    roleName: 'SeaLlamas log sender'
    description: 'Send resource logs to the central workspace. Does not allow running queries.'
    type: 'CustomRole'
    permissions: [
      {
        actions: [
          'Microsoft.OperationalInsights/workspaces/read'
          'Microsoft.OperationalInsights/workspaces/sharedKeys/action'
        ]
      }
    ]
    assignableScopes: [
      managementGroup().id
    ]
  }
}

module workloadLogAccess './modules/subscription-role.bicep' = [for (workload, i) in workloads: {
  scope: subscription(platformSubscriptionId)
  params: {
    principalId: identities[firstWorkload + i].outputs.principalId
    roleDefinitionId: logSenderRole.id
  }
}]

module workloadHubAccess './modules/subscription-role.bicep' = [for (workload, i) in workloads: {
  scope: subscription(platformSubscriptionId)
  params: {
    principalId: identities[firstWorkload + i].outputs.principalId
    roleDefinitionId: spokeConnectorRole.id
  }
}]

// Each of these goes into the matching GitHub environment as AZURE_CLIENT_ID.
output clientIds array = [for (name, i) in identityNames: {
  environment: name
  clientId: identities[i].outputs.clientId
}]
