targetScope = 'managementGroup'

@description('ID of the identity that gets the role.')
param principalId string

@description('Full ID of the role.')
param roleDefinitionId string

@description('For roles that can grant access: the only roles it may hand out. Leave empty for other roles.')
param assignableRoleIds array = []

var roleList = join(assignableRoleIds, ', ')
var condition = '((!(ActionMatches{\'Microsoft.Authorization/roleAssignments/write\'})) OR (@Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${roleList}})) AND ((!(ActionMatches{\'Microsoft.Authorization/roleAssignments/delete\'})) OR (@Resource[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${roleList}}))'

resource assignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: getRoleAssignmentName({
    scope: managementGroup().id
    principalId: principalId
    roleDefinitionId: roleDefinitionId
  })
  properties: {
    principalId: principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: roleDefinitionId
    condition: empty(assignableRoleIds) ? null : condition
    conditionVersion: empty(assignableRoleIds) ? null : '2.0'
  }
}
