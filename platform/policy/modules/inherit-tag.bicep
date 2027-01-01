targetScope = 'managementGroup'

@description('The tag to copy from the resource group.')
param tagName string

@description('Azure region for the policy identity.')
param location string

// Tag Contributor can change tags and nothing else about a resource.
var roleId = tenantResourceId('Microsoft.Authorization/roleDefinitions', '4a9ae827-6dc8-4573-8ac7-8239d42aa03f')

// Same rule as Microsoft's "Inherit a tag from the resource group if missing".
// Theirs asks for Contributor, and a built-in policy can't be edited, so this is our own copy.
resource inheritTag 'Microsoft.Authorization/policyDefinitions@2025-03-01' = {
  name: 'inherit-tag-if-missing'
  properties: {
    displayName: 'Copy a tag from the resource group if it is missing'
    description: 'Adds the tag when a resource is created or updated without it. Never overwrites a value that is already there.'
    policyType: 'Custom'
    mode: 'Indexed' // only resource types that support tags
    metadata: {
      category: 'Tags'
      version: '1.0.0'
    }
    parameters: {
      tagName: {
        type: 'String'
        metadata: {
          displayName: 'Tag name'
          description: 'The tag to copy, such as owner.'
        }
      }
    }
    policyRule: {
      if: {
        allOf: [
          {
            field: '[concat(\'tags[\', parameters(\'tagName\'), \']\')]'
            exists: 'false'
          }
          {
            value: '[resourceGroup().tags[parameters(\'tagName\')]]'
            notEquals: ''
          }
        ]
      }
      then: {
        effect: 'modify'
        details: {
          roleDefinitionIds: [
            roleId
          ]
          operations: [
            {
              operation: 'add'
              field: '[concat(\'tags[\', parameters(\'tagName\'), \']\')]'
              value: '[resourceGroup().tags[parameters(\'tagName\')]]'
            }
          ]
        }
      }
    }
  }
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
