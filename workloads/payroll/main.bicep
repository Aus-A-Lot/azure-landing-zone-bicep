targetScope = 'subscription'

@description('Azure region for all resources in this file.')
param location string

@description('Environment name, used in resource names and tags.')
@allowed([
  'dev'
  'test'
  'prod'
])
param environmentName string

var tags = {
  environment: environmentName
  workload: 'payroll'
  owner: 'payroll-team'
  managedBy: 'bicep'
}

resource payrollRg 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: 'rg-payroll-${environmentName}-${location}-001'
  location: location
  tags: tags
}

output resourceGroupId string = payrollRg.id
