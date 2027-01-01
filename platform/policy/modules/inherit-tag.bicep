targetScope = 'managementGroup'

@description('The tag to copy from the resource group.')
param tagName string

@description('Azure region for the policy identity.')
param location string

// Contributor, the role Microsoft lists for this rule
var roleId = tenantResourceId('Microsoft.Authorization/roleDefinitions', 'b24988ac-6180-42a0-ab88-20f7382dd24c')

// Microsoft's rule: copy a tag from the resource group if it's missing
resource inheritTag 'Microsoft.Authorization/policyDefinitions@2025-03-01' existing = {
  scope: tenant()
  name: 'ea3f2387-9b95-492a-a190-fcdc54f7b070'
}

// Turn it on, with its own managed identity
resource assignment 'Microsoft.Authorization/policyAssignments@2025-03-01' = {
  name: 'inherit-${tagName}-tag'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    displayName: 'Copy the ${tagName} tag from the resource group'
    policyDefinitionId: inheritTag.id
    parameters: {
      tagName: {
        value: tagName
      }
    }
  }
}

// Let that identity fix resources
resource access 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(assignment.id, roleId)
  properties: {
    principalId: assignment.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: roleId
  }
}
