@description('Name of the managed identity.')
param identityName string

@description('Azure region for the managed identity.')
param location string

@description('The repo as GitHub writes it in a sign-in token.')
param githubRepo string

@description('The only GitHub environment allowed to use this identity.')
param githubEnvironment string

@description('Tags for the managed identity.')
param tags object

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: identityName
  location: location
  tags: tags
}

// This is what replaces a password. Azure only accepts a token from this repo and this environment.
resource github 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2024-11-30' = {
  parent: identity
  name: 'github-${githubEnvironment}'
  properties: {
    issuer: 'https://token.actions.githubusercontent.com'
    audiences: [
      'api://AzureADTokenExchange'
    ]
    subject: 'repo:${githubRepo}:environment:${githubEnvironment}'
  }
}

output principalId string = identity.properties.principalId
output clientId string = identity.properties.clientId
