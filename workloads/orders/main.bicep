targetScope = 'subscription'

@description('Azure region for all resources in this file.')
param location string

@description('Environment name, used in resource names and tags.')
@allowed([
  'dev'
  'test'
  'prod'
])
param environmentName string

@description('How many copies of the data Azure keeps, and where.')
param storageSku string

@description('ID of the Entra group for the orders developers.')
param developersGroupId string

@description('Role the developers get in this environment.')
param developersRole string

@description('Stop anyone from permanently deleting the key vault early. Cannot be undone.')
param keyVaultPurgeProtection bool

@description('Days a deleted key vault or secret can still be recovered.')
param keyVaultRecoveryDays int

@description('Address range for the orders network in this environment.')
param addressPrefix string

@description('Subscription the hub and the log workspace are in. Defaults to the one you are deploying to.')
param hubSubscriptionId string = subscription().subscriptionId

@description('Resource group the hub is in.')
param hubResourceGroupName string

@description('Name of the hub network.')
param hubVnetName string

@description('Resource group the log workspace is in.')
param logResourceGroupName string

@description('Name of the log workspace.')
param logWorkspaceName string

@description('Private address of the hub gateway that handles internet traffic.')
param outboundGatewayIp string

var tags = {
  environment: environmentName
  workload: 'orders'
  owner: 'orders-team'
  managedBy: 'bicep'
}

var blobZoneName = 'privatelink.blob.${environment().suffixes.storage}'
var vaultZoneName = 'privatelink.vaultcore.azure.net'

// The hub and its DNS zones belong to the network team. Deploy platform/connectivity first.
resource hubRg 'Microsoft.Resources/resourceGroups@2025-04-01' existing = {
  scope: subscription(hubSubscriptionId)
  name: hubResourceGroupName
}

resource hub 'Microsoft.Network/virtualNetworks@2024-10-01' existing = {
  scope: hubRg
  name: hubVnetName
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = {
  scope: resourceGroup(hubSubscriptionId, logResourceGroupName)
  name: logWorkspaceName
}

resource blobZone 'Microsoft.Network/privateDnsZones@2024-06-01' existing = {
  scope: hubRg
  name: blobZoneName
}

resource vaultZone 'Microsoft.Network/privateDnsZones@2024-06-01' existing = {
  scope: hubRg
  name: vaultZoneName
}

resource ordersRg 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: 'rg-orders-${environmentName}-${location}-001'
  location: location
  tags: tags
}

module appIdentity './modules/identity.bicep' = {
  scope: ordersRg
  params: {
    identityName: 'id-orders-${environmentName}-${location}-001'
    location: location
    tags: tags
  }
}

module storage './modules/storage.bicep' = {
  scope: ordersRg
  params: {
    location: location
    environmentName: environmentName
    storageSku: storageSku
    logWorkspaceId: logWorkspace.id
    tags: tags
  }
}

module appBlobAccess './modules/blob-access.bicep' = {
  scope: ordersRg
  params: {
    storageName: storage.outputs.name
    principalId: appIdentity.outputs.principalId
  }
}

module keyVault './modules/key-vault.bicep' = {
  scope: ordersRg
  params: {
    location: location
    environmentName: environmentName
    purgeProtection: keyVaultPurgeProtection
    recoveryDays: keyVaultRecoveryDays
    logWorkspaceId: logWorkspace.id
    principalId: appIdentity.outputs.principalId
    tags: tags
  }
}

module network '../../modules/spoke-network.bicep' = {
  scope: ordersRg
  params: {
    workloadName: 'orders'
    environmentName: environmentName
    location: location
    addressPrefix: addressPrefix
    hubVnetId: hub.id
    outboundGatewayIp: outboundGatewayIp
    tags: tags
  }
}

module hubConnection '../../platform/connectivity/modules/connect-spoke.bicep' = {
  scope: hubRg
  params: {
    hubVnetName: hubVnetName
    spokeVnetName: network.outputs.name
    spokeVnetId: network.outputs.id
    privateDnsZoneNames: [
      blobZoneName
      vaultZoneName
    ]
  }
}

module storageEndpoint '../../modules/private-endpoint.bicep' = {
  scope: ordersRg
  params: {
    endpointName: 'pe-orders-blob-${environmentName}-${location}-001'
    location: location
    subnetId: network.outputs.privateEndpointSubnetId
    targetId: storage.outputs.id
    groupId: 'blob'
    privateDnsZoneId: blobZone.id
    tags: tags
  }
}

module keyVaultEndpoint '../../modules/private-endpoint.bicep' = {
  scope: ordersRg
  params: {
    endpointName: 'pe-orders-vault-${environmentName}-${location}-001'
    location: location
    subnetId: network.outputs.privateEndpointSubnetId
    targetId: keyVault.outputs.id
    groupId: 'vault'
    privateDnsZoneId: vaultZone.id
    tags: tags
  }
}

module developersAccess './modules/role-assignment.bicep' = {
  scope: ordersRg
  params: {
    groupId: developersGroupId
    roleName: developersRole
  }
}

output resourceGroupId string = ordersRg.id
output storageName string = storage.outputs.name
output keyVaultName string = keyVault.outputs.name
