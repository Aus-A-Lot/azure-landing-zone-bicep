targetScope = 'subscription'

@description('Azure region for all resources in this file.')
param location string = 'eastus2'

@description('Environment name, used in resource names and tags.')
param environmentName string = 'prod'

var tags = {
  environment: environmentName
  workload: 'logging'
  owner: 'platform-team'
  managedBy: 'bicep'
}

resource loggingRg 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: 'rg-logging-${environmentName}-${location}-001'
  location: location
  tags: tags
}

module logWorkspace './modules/workspace.bicep' = {
  scope: loggingRg
  params: {
    workspaceName: 'log-platform-${environmentName}-${location}-001'
    location: location
    tags: tags
  }
}

output resourceGroupId string = loggingRg.id
output workspaceId string = logWorkspace.outputs.id
