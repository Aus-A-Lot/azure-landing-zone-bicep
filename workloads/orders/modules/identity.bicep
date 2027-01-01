@description('Name of the managed identity.')
param identityName string

@description('Azure region for the managed identity.')
param location string

@description('Tags for the managed identity.')
param tags object

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: identityName
  location: location
  tags: tags
}

output principalId string = identity.properties.principalId
