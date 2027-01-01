using './main.bicep'

param location = 'eastus2'
param environmentName = 'prod'
param storageSku = 'Standard_ZRS'
param developersGroupId = readEnvironmentVariable('ORDERS_DEVELOPERS_GROUP_ID')
param developersRole = 'Reader'
