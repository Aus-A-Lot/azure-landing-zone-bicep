targetScope = 'managementGroup'

@description('Azure regions where resources can be created.')
param allowedLocations array

@description('Audit only reports a problem. Deny blocks it.')
@allowed([
  'Audit'
  'Deny'
])
param effect string

@description('Azure region for policy identities.')
param location string

// Both of Microsoft's built-in rules take the same two settings
var ruleSettings = {
  listOfAllowedLocations: {
    value: allowedLocations
  }
  effect: {
    value: effect
  }
}

// Rule 1: where resources can go
resource resourceLocations 'Microsoft.Authorization/policyDefinitions@2025-03-01' existing = {
  scope: tenant()
  name: 'e56962a6-4747-49cd-b67b-bf8b01975c4c'
}

// Rule 2: where resource groups can go
resource groupLocations 'Microsoft.Authorization/policyDefinitions@2025-03-01' existing = {
  scope: tenant()
  name: 'e765b5de-1225-4ba3-bd56-1ac6695af988'
}

// The initiative: both rules in one bundle
resource locationRules 'Microsoft.Authorization/policySetDefinitions@2025-03-01' = {
  name: 'location-rules'
  properties: {
    displayName: 'SeaLlamas location rules'
    policyType: 'Custom'
    policyDefinitions: [
      {
        policyDefinitionReferenceId: 'resource-locations'
        policyDefinitionId: resourceLocations.id
        parameters: ruleSettings
      }
      {
        policyDefinitionReferenceId: 'group-locations'
        policyDefinitionId: groupLocations.id
        parameters: ruleSettings
      }
    ]
  }
}

// Turn the bundle on
resource assignment 'Microsoft.Authorization/policyAssignments@2025-03-01' = {
  name: 'location-rules'
  properties: {
    displayName: 'SeaLlamas location rules'
    policyDefinitionId: locationRules.id
  }
}

// Fix missing owner tags
module inheritOwnerTag './modules/inherit-tag.bicep' = {
  params: {
    tagName: 'owner'
    location: location
  }
}
