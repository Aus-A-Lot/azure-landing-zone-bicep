@description('Name of the hub network.')
param vnetName string

@description('Azure region for the hub network.')
param location string

@description('Address range for the hub network.')
param addressPrefix string

@description('Tags for the hub network.')
param tags object

// Azure requires these exact subnet names. They're empty for now, but the
// space is set aside so adding a firewall, VPN or Bastion doesn't mean re-addressing.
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
    ]
  }
}

output id string = hub.id
output name string = hub.name
