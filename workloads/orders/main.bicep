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

var tags = {
  environment: environmentName
  workload: 'orders'
  owner: 'orders-team'
  managedBy: 'bicep'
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
    principalId: appIdentity.outputs.principalId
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
