targetScope = 'subscription'

@description('Azure region for the hub.')
param location string

@description('Environment name, used in resource names and tags. There is one hub, shared by every spoke.')
param environmentName string = 'prod'

@description('Address range for the hub network.')
param hubAddressPrefix string

@description('Address range that covers every spoke.')
param spokeAddressRange string

@description('Name of the admin account on the Linux gateway.')
param gatewayAdminUsername string

@description('Public half of the SSH key for the Linux gateway.')
param gatewayPublicKey string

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
    spokeAddressRange: spokeAddressRange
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

module linuxGateway './modules/linux-gateway.bicep' = {
  scope: hubRg
  params: {
    environmentName: environmentName
    location: location
    subnetId: hub.outputs.linuxGatewaySubnetId
    privateIpAddress: hub.outputs.linuxGatewayIp
    spokeAddressRange: spokeAddressRange
    adminUsername: gatewayAdminUsername
    adminPublicKey: gatewayPublicKey
    tags: tags
  }
}

output hubResourceGroupName string = hubRg.name
output hubVnetName string = hub.outputs.name
output outboundGatewayIp string = linuxGateway.outputs.privateIpAddress
