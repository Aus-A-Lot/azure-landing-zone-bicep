using './main.bicep'

param location = 'eastus2'
param environmentName = 'dev'
param storageSku = 'Standard_LRS'
param developersGroupId = readEnvironmentVariable('ORDERS_DEVELOPERS_GROUP_ID')
param developersRole = 'Contributor'
