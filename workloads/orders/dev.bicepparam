using './main.bicep'

param location = 'eastus2'
param environmentName = 'dev'
param storageSku = 'Standard_LRS'
param developersGroupId = readEnvironmentVariable('ORDERS_DEVELOPERS_GROUP_ID')
param developersRole = 'Contributor'
param keyVaultPurgeProtection = false
param keyVaultRecoveryDays = 7
param addressPrefix = '10.1.0.0/24'
param hubSubscriptionId = readEnvironmentVariable('PLATFORM_SUBSCRIPTION_ID')
param hubResourceGroupName = 'rg-hub-prod-eastus2-001'
param hubVnetName = 'vnet-hub-prod-eastus2-001'
param outboundGatewayIp = '10.0.0.196'
param logResourceGroupName = 'rg-logging-prod-eastus2-001'
param logWorkspaceName = 'log-platform-prod-eastus2-001'
