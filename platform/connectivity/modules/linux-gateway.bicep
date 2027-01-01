// A small Linux VM that gives the spokes a filtered way out to the internet.
// Stands in for Azure Firewall. The README covers why, and when not to do this.

@description('Environment name, used in resource names.')
param environmentName string

@description('Azure region for the gateway.')
param location string

@description('ID of the subnet the gateway sits in. Keep it separate from anything that routes through it.')
param subnetId string

@description('Fixed private address. Spokes use this as their next hop.')
param privateIpAddress string

@description('Address range that covers every spoke.')
param spokeAddressRange string

@description('VM size.')
param vmSize string = 'Standard_B2ts_v2'

@description('Name of the admin account on the VM.')
param adminUsername string

@description('Public half of the admin SSH key.')
param adminPublicKey string

@description('Tags for the gateway.')
param tags object

var suffix = 'gateway-${environmentName}-${location}-001'
var firewallRules = replace(loadTextContent('../gateway/nftables.conf'), '__SPOKE_RANGE__', spokeAddressRange)
var cloudInit = replace(loadTextContent('../gateway/cloud-init.yaml'), '__NFTABLES_CONF__', base64(firewallRules))

resource publicIp 'Microsoft.Network/publicIPAddresses@2024-10-01' = {
  name: 'pip-${suffix}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2024-10-01' = {
  name: 'nic-${suffix}'
  location: location
  tags: tags
  properties: {
    // Azure drops traffic that isn't addressed to the VM unless this is on.
    // Linux needs its own setting too, which cloud-init handles.
    enableIPForwarding: true
    ipConfigurations: [
      {
        name: 'primary'
        properties: {
          privateIPAllocationMethod: 'Static'
          privateIPAddress: privateIpAddress
          subnet: {
            id: subnetId
          }
          publicIPAddress: {
            id: publicIp.id
          }
        }
      }
    ]
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2024-07-01' = {
  name: 'vm-${suffix}'
  location: location
  tags: tags
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    securityProfile: {
      securityType: 'TrustedLaunch'
      uefiSettings: {
        secureBootEnabled: true
        vTpmEnabled: true
      }
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: 'ubuntu-24_04-lts'
        sku: 'server'
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
        managedDisk: {
          storageAccountType: 'StandardSSD_LRS'
        }
      }
    }
    osProfile: {
      computerName: 'gateway'
      adminUsername: adminUsername
      customData: base64(cloudInit)
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [
            {
              path: '/home/${adminUsername}/.ssh/authorized_keys'
              keyData: adminPublicKey
            }
          ]
        }
        // Patches itself. A reboot means a short outage, because there's only one.
        patchSettings: {
          patchMode: 'AutomaticByPlatform'
          automaticByPlatformSettings: {
            rebootSetting: 'IfRequired'
          }
        }
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nic.id
        }
      ]
    }
    diagnosticsProfile: {
      bootDiagnostics: {
        enabled: true
      }
    }
  }
}

output privateIpAddress string = privateIpAddress
