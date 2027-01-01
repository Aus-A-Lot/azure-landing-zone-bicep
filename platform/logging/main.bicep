targetScope = 'subscription'

@description('Azure region for all resources in this file.')
param location string = 'eastus2'

@description('Environment name, used in resource names and tags.')
param environmentName string = 'prod'

@description('Subscriptions whose activity log goes to the workspace.')
param subscriptionIds array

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

// union drops repeats, for when several environments share a subscription.
module activityLogs './modules/activity-log.bicep' = [for id in union(subscriptionIds, subscriptionIds): {
  scope: subscription(id)
  params: {
    workspaceId: logWorkspace.outputs.id
  }
}]

output resourceGroupId string = loggingRg.id
output workspaceId string = logWorkspace.outputs.id
