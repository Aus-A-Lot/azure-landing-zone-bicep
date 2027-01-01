using './main.bicep'

param location = 'eastus2'
param environmentName = 'prod'
param subscriptionIds = [
  readEnvironmentVariable('PLATFORM_SUBSCRIPTION_ID')
  readEnvironmentVariable('DEV_SUBSCRIPTION_ID')
  readEnvironmentVariable('TEST_SUBSCRIPTION_ID')
  readEnvironmentVariable('PROD_SUBSCRIPTION_ID')
]
