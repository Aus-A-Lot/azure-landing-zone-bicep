@description('ID of the Entra group that gets the role.')
param groupId string

@description('Role the group gets on this resource group.')
@allowed([
  'Contributor'
  'Reader'
])
param roleName string

// Built-in role IDs. These are the same in every Azure tenant.
var roleIds = {
  Contributor: 'b24988ac-6180-42a0-ab88-20f7382dd24c'
  Reader: 'acdd72a7-3385-48ef-bd42-f606fba81ae7'
}

var roleId = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleIds[roleName])

resource assignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: getRoleAssignmentName({
    scope: resourceGroup().id
    principalId: groupId
    roleDefinitionId: roleId
  })
  properties: {
    principalId: groupId
    principalType: 'Group'
    roleDefinitionId: roleId
  }
}
