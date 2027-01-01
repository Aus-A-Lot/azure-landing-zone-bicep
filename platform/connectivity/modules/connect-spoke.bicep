// The hub's half of connecting a spoke. Runs in the hub's resource group.

@description('Name of the hub network.')
param hubVnetName string

@description('Name of the spoke network.')
param spokeVnetName string

@description('ID of the spoke network.')
param spokeVnetId string

@description('Private DNS zones the spoke needs to look up names in.')
param privateDnsZoneNames array

resource hub 'Microsoft.Network/virtualNetworks@2024-10-01' existing = {
  name: hubVnetName
}

resource peering 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-10-01' = {
  parent: hub
  name: 'peer-${spokeVnetName}'
  properties: {
    remoteVirtualNetwork: {
      id: spokeVnetId
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: false
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}

resource zones 'Microsoft.Network/privateDnsZones@2024-06-01' existing = [for zoneName in privateDnsZoneNames: {
  name: zoneName
}]

resource links 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = [for (zoneName, i) in privateDnsZoneNames: {
  parent: zones[i]
  name: 'link-${spokeVnetName}'
  location: 'global'
  properties: {
    registrationEnabled: false
    virtualNetwork: {
      id: spokeVnetId
    }
  }
}]
