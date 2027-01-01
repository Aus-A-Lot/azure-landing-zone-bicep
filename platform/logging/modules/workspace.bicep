// Log Analytics workspace. Scope: resource group (the default).

@description('Name of the workspace.')
param workspaceName string

@description('Region for the workspace.')
param location string

@description('Tags for the workspace.')
param tags object

@description('Hard stop on daily ingestion, in GB. Keeps a noisy resource from running up a bill.')
@minValue(1)
param dailyQuotaGb int = 1

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
    workspaceCapping: {
      dailyQuotaGb: dailyQuotaGb
    }
  }
}

output id string = workspace.id
