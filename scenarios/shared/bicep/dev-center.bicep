
@description('Required. Name of the DevCenter. It must be between 4 and 26 characters')
@minLength(4)
@maxLength(26)
param devCenterName string

@description('Required. Name of the DevCenter Project. It must be between 4 and 63 characters')
@minLength(4)
@maxLength(63)
param devCenterProjectName string = 'DevCenterProject'

@description('Azure region where the resources will be deployed in')
param location string

param tags object = {}

resource devCenter 'Microsoft.DevCenter/devcenters@2025-04-01-preview' = {
  name: devCenterName
  location: location
  tags: tags
  identity: {
    type: 'None'
  }
  properties: {
    projectCatalogSettings: {
      catalogItemSyncEnableStatus: 'Disabled'
    }
    networkSettings: {
      microsoftHostedNetworkEnableStatus: 'Disabled'
    }
    devBoxProvisioningSettings: {
      installAzureMonitorAgentEnableStatus: 'Disabled'
    }
  }
}

resource devCenterProject 'Microsoft.DevCenter/projects@2025-04-01-preview' = {
  name: devCenterProjectName
  location: location
  tags: union( tags, {
    'hidden-title': devCenterProjectName
  })
  properties: {
    devCenterId: devCenter.id
    displayName: devCenterProjectName
    catalogSettings: {
      catalogItemSyncTypes: []
    }
    customizationSettings: {
      userCustomizationsEnableStatus: 'Disabled'
    }
  }
}
