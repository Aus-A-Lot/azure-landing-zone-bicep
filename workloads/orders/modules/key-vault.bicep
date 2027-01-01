@description('Azure region for the key vault.')
param location string

@description('Environment name, used in the key vault name.')
param environmentName string

@description('ID of the app identity that reads secrets.')
param principalId string

@description('Stop anyone from permanently deleting the vault or its secrets early. Cannot be turned off once it is on.')
param purgeProtection bool

@description('Days a deleted vault or secret can still be recovered. Cannot be changed after the vault is created.')
@minValue(7)
@maxValue(90)
param recoveryDays int

@description('ID of the central Log Analytics workspace.')
param logWorkspaceId string

@description('Tags for the key vault.')
param tags object

// Key Vault Secrets User: read secrets, nothing else.
var roleId = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')

resource vault 'Microsoft.KeyVault/vaults@2026-02-01' = {
  name: 'kv-orders-${environmentName}-${take(uniqueString(resourceGroup().id), 8)}'
  location: location
  tags: tags
  properties: {
    tenantId: tenant().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: recoveryDays
    // Azure only accepts true here, so leave it out instead of sending false.
    enablePurgeProtection: purgeProtection ? true : null
    publicNetworkAccess: 'Disabled'
  }
}

resource secretsAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: vault
  name: guid(vault.id, principalId, roleId)
  properties: {
    principalId: principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: roleId
  }
}

// Who read or changed a secret, and who was refused.
resource logs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: vault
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

output id string = vault.id
output name string = vault.name
