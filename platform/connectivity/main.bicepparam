using './main.bicep'

param location = 'eastus2'
param hubAddressPrefix = '10.0.0.0/22'
param spokeAddressRange = '10.1.0.0/16'
param gatewayPublicKey = readEnvironmentVariable('GATEWAY_SSH_PUBLIC_KEY')
param gatewayAdminUsername = 'azureadmin'
