// A workload's network: one subnet for the app, one for private endpoints,
// peered to the hub. Any team can use this.

@description('Name of the workload, used in resource names.')
param workloadName string

@description('Environment name, used in resource names.')
param environmentName string

@description('Azure region for the network.')
param location string

@description('Address range for the spoke. It gets split into /26 subnets, so use a /25 or bigger.')
param addressPrefix string

@description('ID of the hub network to peer with.')
param hubVnetId string

@description('Private address of the hub gateway that handles internet traffic.')
param outboundGatewayIp string

@description('Tags for the network.')
param tags object

var suffix = '${workloadName}-${environmentName}-${location}-001'
var appSubnetPrefix = cidrSubnet(addressPrefix, 26, 0)
var privateEndpointSubnetPrefix = cidrSubnet(addressPrefix, 26, 1)
var privateEndpointSubnetName = 'snet-private-endpoints'

resource appNsg 'Microsoft.Network/networkSecurityGroups@2024-10-01' = {
  name: 'nsg-app-${suffix}'
  location: location
  tags: tags
  properties: {
    securityRules: []
  }
}

// Everything headed for the internet goes to the hub first.
resource appRoutes 'Microsoft.Network/routeTables@2024-10-01' = {
  name: 'rt-app-${suffix}'
  location: location
  tags: tags
  properties: {
    disableBgpRoutePropagation: true
    routes: [
      {
        name: 'internet-via-hub'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: outboundGatewayIp
        }
      }
    ]
  }
}

resource privateEndpointNsg 'Microsoft.Network/networkSecurityGroups@2024-10-01' = {
  name: 'nsg-private-endpoints-${suffix}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'allow-app-https'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: appSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: privateEndpointSubnetPrefix
          destinationPortRange: '443'
        }
      }
      {
        // Azure's default rules let anything in a peered network through. This stops that.
        name: 'deny-everything-else'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

resource spoke 'Microsoft.Network/virtualNetworks@2024-10-01' = {
  name: 'vnet-${suffix}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        addressPrefix
      ]
    }
    subnets: [
      {
        name: 'snet-app'
        properties: {
          addressPrefix: appSubnetPrefix
          defaultOutboundAccess: false
          networkSecurityGroup: {
            id: appNsg.id
          }
          routeTable: {
            id: appRoutes.id
          }
        }
      }
      {
        name: privateEndpointSubnetName
        properties: {
          addressPrefix: privateEndpointSubnetPrefix
          defaultOutboundAccess: false
          // Without this, the NSG is ignored for private endpoints.
          privateEndpointNetworkPolicies: 'NetworkSecurityGroupEnabled'
          networkSecurityGroup: {
            id: privateEndpointNsg.id
          }
        }
      }
    ]
  }

  resource privateEndpointSubnet 'subnets' existing = {
    name: privateEndpointSubnetName
  }
}

resource peering 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-10-01' = {
  parent: spoke
  name: 'peer-hub'
  properties: {
    remoteVirtualNetwork: {
      id: hubVnetId
    }
    allowVirtualNetworkAccess: true
    // Replies from the internet come back through the hub gateway, so this has to be on.
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}

output id string = spoke.id
output name string = spoke.name
output privateEndpointSubnetId string = spoke::privateEndpointSubnet.id
