@description('Name of the hub network.')
param vnetName string

@description('Azure region for the hub network.')
param location string

@description('Address range for the hub network.')
param addressPrefix string

@description('Address range that covers every spoke.')
param spokeAddressRange string

@description('Tags for the hub network.')
param tags object

var linuxGatewaySubnetName = 'snet-linux-gateway'
var linuxGatewaySubnetPrefix = cidrSubnet(addressPrefix, 27, 6)

resource linuxGatewayNsg 'Microsoft.Network/networkSecurityGroups@2024-10-01' = {
  name: 'nsg-linux-gateway-${location}-001'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'allow-spokes-to-web'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: spokeAddressRange
          sourcePortRange: '*'
          destinationAddressPrefix: 'Internet'
          destinationPortRanges: [
            '80'
            '443'
          ]
        }
      }
      {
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

// Azure requires the first three subnet names exactly as written. They're empty for now,
// but the space is set aside so adding a firewall, VPN or Bastion doesn't mean re-addressing.
resource hub 'Microsoft.Network/virtualNetworks@2024-10-01' = {
  name: vnetName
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
        name: 'AzureFirewallSubnet'
        properties: {
          addressPrefix: cidrSubnet(addressPrefix, 26, 0)
        }
      }
      {
        name: 'GatewaySubnet'
        properties: {
          addressPrefix: cidrSubnet(addressPrefix, 27, 2)
        }
      }
      {
        name: 'AzureBastionSubnet'
        properties: {
          addressPrefix: cidrSubnet(addressPrefix, 26, 2)
        }
      }
      {
        name: linuxGatewaySubnetName
        properties: {
          addressPrefix: linuxGatewaySubnetPrefix
          defaultOutboundAccess: false
          networkSecurityGroup: {
            id: linuxGatewayNsg.id
          }
        }
      }
    ]
  }

  resource linuxGatewaySubnet 'subnets' existing = {
    name: linuxGatewaySubnetName
  }
}

output id string = hub.id
output name string = hub.name
output linuxGatewaySubnetId string = hub::linuxGatewaySubnet.id
// Azure keeps the first few addresses in every subnet, so this is the first one we can use.
output linuxGatewayIp string = cidrHost(linuxGatewaySubnetPrefix, 3)
