targetScope = 'subscription'

@description('ID of the Log Analytics workspace.')
param workspaceId string

// The activity log is the record of who changed what in the subscription.
var categories = [
  'Administrative'
  'Security'
  'Policy'
  'Alert'
  'ServiceHealth'
]

resource activityLog 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'send-to-central-logs'
  properties: {
    workspaceId: workspaceId
    logs: [for category in categories: {
      category: category
      enabled: true
    }]
  }
}
