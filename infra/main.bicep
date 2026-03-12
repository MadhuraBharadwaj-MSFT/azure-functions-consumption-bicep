targetScope = 'subscription'

@minLength(1)
@maxLength(64)
@description('Name of the environment')
param environmentName string

@minLength(1)
@description('Primary location for all resources')
param location string

var abbrs = {
  resourceGroup: 'rg-'
  storageAccount: 'st'
  appServicePlan: 'plan-'
  functionApp: 'func-'
}

var resourceToken = toLower(uniqueString(subscription().id, environmentName, location))
var resourceGroupName = '${abbrs.resourceGroup}${environmentName}'

resource rg 'Microsoft.Resources/resourceGroups@2022-09-01' = {
  name: resourceGroupName
  location: location
  tags: {
    'azd-env-name': environmentName
  }
}

module storage './modules/storage.bicep' = {
  name: 'storage'
  scope: rg
  params: {
    name: '${abbrs.storageAccount}${resourceToken}'
    location: location
    tags: {
      'azd-env-name': environmentName
    }
  }
}

module appServicePlan './modules/appserviceplan.bicep' = {
  name: 'appserviceplan'
  scope: rg
  params: {
    name: '${abbrs.appServicePlan}${environmentName}'
    location: location
    tags: {
      'azd-env-name': environmentName
    }
  }
}

module functionApp './modules/functionapp.bicep' = {
  name: 'functionapp'
  scope: rg
  params: {
    name: '${abbrs.functionApp}${environmentName}-${resourceToken}'
    location: location
    appServicePlanId: appServicePlan.outputs.id
    storageAccountName: storage.outputs.name
    tags: {
      'azd-env-name': environmentName
      'azd-service-name': 'api'
    }
  }
}

module rbac './modules/rbac.bicep' = {
  name: 'rbac'
  scope: rg
  params: {
    storageAccountName: storage.outputs.name
    functionAppPrincipalId: functionApp.outputs.identityPrincipalId
  }
}

output AZURE_FUNCTION_URI string = functionApp.outputs.uri
output AZURE_FUNCTION_NAME string = functionApp.outputs.name
output AZURE_RESOURCE_GROUP string = rg.name
