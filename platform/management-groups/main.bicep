targetScope = 'managementGroup'

@description('ID of the top management group. It is also the start of every child ID.')
param rootName string

// The groups that sit under each parent
var rootChildren = [
  { id: 'sandbox', displayName: 'Sandbox' }
  { id: 'decommissioned', displayName: 'Decommissioned' }
]

var platformChildren = [
  { id: 'management', displayName: 'Management' }
  { id: 'connectivity', displayName: 'Connectivity' }
  { id: 'identity', displayName: 'Identity' }
  { id: 'security', displayName: 'Security' }
]

var landingZoneChildren = [
  { id: 'corp', displayName: 'Corp' }
  { id: 'online', displayName: 'Online' }
]

// Directly under SeaLlamas
resource platform 'Microsoft.Management/managementGroups@2023-04-01' = {
  scope: tenant()
  name: '${rootName}-platform'
  properties: {
    displayName: 'Platform'
    details: {
      parent: {
        id: managementGroup().id
      }
    }
  }
}

resource landingZones 'Microsoft.Management/managementGroups@2023-04-01' = {
  scope: tenant()
  name: '${rootName}-landingzones'
  properties: {
    displayName: 'Landing zones'
    details: {
      parent: {
        id: managementGroup().id
      }
    }
  }
}

resource rootGroups 'Microsoft.Management/managementGroups@2023-04-01' = [for group in rootChildren: {
  scope: tenant()
  name: '${rootName}-${group.id}'
  properties: {
    displayName: group.displayName
    details: {
      parent: {
        id: managementGroup().id
      }
    }
  }
}]

// Under Platform
resource platformGroups 'Microsoft.Management/managementGroups@2023-04-01' = [for group in platformChildren: {
  scope: tenant()
  name: '${rootName}-${group.id}'
  properties: {
    displayName: group.displayName
    details: {
      parent: {
        id: platform.id
      }
    }
  }
}]

// Under Landing zones
resource landingZoneGroups 'Microsoft.Management/managementGroups@2023-04-01' = [for group in landingZoneChildren: {
  scope: tenant()
  name: '${rootName}-${group.id}'
  properties: {
    displayName: group.displayName
    details: {
      parent: {
        id: landingZones.id
      }
    }
  }
}]

output platformId string = platform.id
output landingZonesId string = landingZones.id
