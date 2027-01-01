targetScope = 'subscription'

@description('Azure region for the hub.')
param location string

@description('Environment name, used in resource names and tags. There is one hub, shared by every spoke.')
param environmentName string = 'prod'

@description('Address range for the hub network.')
param hubAddressPrefix string

var tags = {
  environment: environmentName
  workload: 'connectivity'
  owner: 'network-team'
  managedBy: 'bicep'
}

resource hubRg 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: 'rg-hub-${environmentName}-${location}-001'
  location: location
  tags: tags
}

module hub './modules/hub.bicep' = {
  scope: hubRg
  params: {
    vnetName: 'vnet-hub-${environmentName}-${location}-001'
    location: location
    addressPrefix: hubAddressPrefix
    tags: tags
  }
}

module privateDns './modules/private-dns.bicep' = {
  scope: hubRg
  params: {
    hubVnetId: hub.outputs.id
    tags: tags
  }
}

output hubResourceGroupName string = hubRg.name
output hubVnetName string = hub.outputs.name
