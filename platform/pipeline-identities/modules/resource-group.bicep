targetScope = 'subscription'

@description('Name of the resource group.')
param resourceGroupName string

@description('Azure region for the resource group.')
param location string

@description('Tags for the resource group.')
param tags object

resource rg 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}
