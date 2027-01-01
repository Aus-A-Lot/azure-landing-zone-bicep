@description('Name of the private endpoint.')
param endpointName string

@description('Azure region for the private endpoint.')
param location string

@description('ID of the subnet the endpoint gets its address from.')
param subnetId string

@description('ID of the resource to reach privately.')
param targetId string

@description('Which part of the resource to connect to, for example blob or vault.')
param groupId string

@description('ID of the private DNS zone that holds the name.')
param privateDnsZoneId string

@description('Tags for the private endpoint.')
param tags object

resource endpoint 'Microsoft.Network/privateEndpoints@2024-10-01' = {
  name: endpointName
  location: location
  tags: tags
  properties: {
    subnet: {
      id: subnetId
    }
    privateLinkServiceConnections: [
      {
        name: endpointName
        properties: {
          privateLinkServiceId: targetId
          groupIds: [
            groupId
          ]
        }
      }
    ]
  }
}

// Keeps the DNS record in step with the endpoint's address.
resource dns 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-10-01' = {
  parent: endpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: groupId
        properties: {
          privateDnsZoneId: privateDnsZoneId
        }
      }
    ]
  }
}
