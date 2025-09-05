extension microsoftGraphV1

@description('Required. Name of the DevCenter Project. It must be between 4 and 63 characters')
@minLength(4)
@maxLength(63)
param devCenterProjectName string = 'DevCenterProject'

@description('Azure region where the resources will be deployed in')
param location string

param tags object = {}

@description('Required. Name of the Managed DevOps Pool. It must be between 4 and 64 characters')
@minLength(4)
@maxLength(64)
param managedDevOpsPoolName string

param azureDevOpsOrganization string

param vnetName string
param managedDevOpsPoolSubnetName string
param managedDevOpsPoolUserAssignedIdentity string

var devOpsInfrastructureServicePrincipalAppId = '31687f79-5e43-4c1e-8c63-d9f4bff5cf8b'
var readerRoleGuid = 'acdd72a7-3385-48ef-bd42-f606fba81ae7'
var networkContributerRoleGuid = '4d97b98b-1d4f-4787-a291-c67834d212e7'


resource devCenterProject 'Microsoft.DevCenter/projects@2025-04-01-preview' existing = {
  name: devCenterProjectName
}

resource vnet 'Microsoft.Network/virtualNetworks@2024-07-01' existing = {
  name: vnetName

  resource managedDevOpsSubnet 'subnets' existing = {
    name: managedDevOpsPoolSubnetName
  }
}

resource devOpsInfrastructureServicePrincipal 'Microsoft.Graph/servicePrincipals@v1.0' existing = {
  appId: devOpsInfrastructureServicePrincipalAppId
}

module devOpsInfrastructureReaderRoleAssignment 'role-assignments/role-assignment.bicep' = {
  name: take('devOpsInfrastructureReaderRoleAssignment-${deployment().name}', 64)
  params: {
    name: 'ra-devOpsInfrastructureReaderRoleAssignment'
    principalId: devOpsInfrastructureServicePrincipal.id
    resourceId: vnet.id
    roleDefinitionId: readerRoleGuid
  }
}

module devOpsInfrastructureNetworkContributorRoleAssignment 'role-assignments/role-assignment.bicep' = {
  name: take('devOpsInfrastructureNetworkContributorRoleAssignment-${deployment().name}', 64)
  params: {
    name: 'ra-devOpsInfrastructureNetworkContributorRoleAssignment'
    principalId: devOpsInfrastructureServicePrincipal.id
    resourceId: vnet.id
    roleDefinitionId: networkContributerRoleGuid
  }
}

@description('A user-assigned managed identity that enables Managed DevOps Pool to access other resources.')
module userAssignedIdentity 'managed-identity.bicep' = {
  name: take('managedDevOpsPoolUserAssignedIdentity-Deployment-${uniqueString(resourceGroup().id)}', 64)
  params: {
    name: managedDevOpsPoolUserAssignedIdentity
    location: location
    tags: tags
  }
}

resource managedDevOpsPool 'Microsoft.DevOpsInfrastructure/pools@2025-01-21' = {
  name: managedDevOpsPoolName
  location: location
  tags: tags
  dependsOn: [
    devOpsInfrastructureReaderRoleAssignment
    devOpsInfrastructureNetworkContributorRoleAssignment
    userAssignedIdentity
  ]
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${resourceId('Microsoft.ManagedIdentity/userAssignedIdentities', managedDevOpsPoolUserAssignedIdentity)}': {}
    }
  }
  properties: {
    organizationProfile: {
      organizations: [
        {
          url: 'https://dev.azure.com/${azureDevOpsOrganization}'
          projects: []
          parallelism: 2
          openAccess: false
        }
      ]
      permissionProfile: {
        kind: 'Inherit'
      }
      kind: 'AzureDevOps'
    }
    devCenterProjectResourceId: devCenterProject.id
    maximumConcurrency: 2
    agentProfile: {
      kind: 'Stateless'
      resourcePredictionsProfile: {
        predictionPreference: 'MostCostEffective'
        kind: 'Automatic'
      }
    }
    fabricProfile: {
      sku: {
        name: 'Standard_D2ads_v5'
      }
      images: [
        {
          resourceId: '/Subscriptions/${subscription().subscriptionId}/Providers/Microsoft.Compute/Locations/${location}/publishers/canonical/artifacttypes/vmimage/offers/ubuntu-24_04-lts/skus/server/versions/latest'
          aliases: []
          buffer: '*'
        }
        {
          aliases: [
            'windows-2025'
          ]
          buffer: '*'
          wellKnownImageName: 'windows-2025/latest'
        }
        {
          aliases: [
            'windows-2022'
          ]
          buffer: '*'
          wellKnownImageName: 'windows-2022/latest'
        }
        {
          aliases: [
            'windows-2019'
          ]
          buffer: '*'
          wellKnownImageName: 'windows-2019/latest'
        }
        {
          aliases: [
            'ubuntu-24.04'
          ]
          buffer: '*'
          wellKnownImageName: 'ubuntu-24.04/latest'
        }
        {
          aliases: [
            'ubuntu-22.04'
          ]
          buffer: '*'
          wellKnownImageName: 'ubuntu-22.04/latest'
        }
      ]
      osProfile: {
        secretsManagementSettings: {
          observedCertificates: []
          keyExportable: false
        }
        logonType: 'Service'
      }
      storageProfile: {
        osDiskStorageAccountType: 'Standard'
        dataDisks: []
      }
      networkProfile: {
        subnetId: vnet::managedDevOpsSubnet.id
      }
      kind: 'Vmss'
    }
  }
}


