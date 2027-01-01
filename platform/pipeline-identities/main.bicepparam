using './main.bicep'

param location = 'eastus2'
param platformSubscriptionId = readEnvironmentVariable('PLATFORM_SUBSCRIPTION_ID')
param devSubscriptionId = readEnvironmentVariable('DEV_SUBSCRIPTION_ID')
param testSubscriptionId = readEnvironmentVariable('TEST_SUBSCRIPTION_ID')
param prodSubscriptionId = readEnvironmentVariable('PROD_SUBSCRIPTION_ID')

// GitHub added the ID numbers for repos created after July 15, 2026. If you fork this, use your own.
param githubRepo = 'Aus-A-Lot@62434491/azure-landing-zone-bicep@1520458669'
