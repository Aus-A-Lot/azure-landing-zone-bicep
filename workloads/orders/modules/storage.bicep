@description('Azure region for the storage account.')
param location string

@description('Environment name, used in the storage account name.')
param environmentName string

@description('How many copies of the data Azure keeps, and where.')
@allowed([
  'Standard_LRS'
  'Standard_ZRS'
])
param storageSku string

@description('ID of the central Log Analytics workspace.')
param logWorkspaceId string

@description('Tags for the storage account.')
param tags object

resource storage 'Microsoft.Storage/storageAccounts@2025-08-01' = {
  name: 'storders${environmentName}${take(uniqueString(resourceGroup().id), 8)}'
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: storageSku
  }
  properties: {
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    publicNetworkAccess: 'Disabled'
  }

  resource blobs 'blobServices' existing = {
    name: 'default'
  }
}

// Who read, wrote or deleted a file.
resource logs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: storage::blobs
  name: 'send-to-central-logs'
  properties: {
    workspaceId: logWorkspaceId
    logs: [
      {
        categoryGroup: 'audit'
        enabled: true
      }
    ]
  }
}

output id string = storage.id
output name string = storage.name
