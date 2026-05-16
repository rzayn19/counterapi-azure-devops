
param location string               // e.g. North Europe
param environmentName string        // e.g. dev
param containerRegistryUrl string   // e.g. counterapiregistry.azurecr.io
param containerRegistryUsername string
param dockerImage string            // e.g. counterapiregistry.azurecr.io/counterapi:42

@secure()
param containerRegistryPassword string



resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-counterapi-${environmentName}'
  location: location
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}


resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-counterapi-${environmentName}'
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logWorkspace.id
  }
}


resource appServicePlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: 'plan-counterapi-${environmentName}'
  location: location
  kind: 'linux'
  sku: {
    name: 'B1'
    tier: 'Basic'
  }
  properties: {
    reserved: true  // mandatory for Linux
  }
}


resource appService 'Microsoft.Web/sites@2023-01-01' = {
  name: 'counterapi-${environmentName}'
  location: location
  properties: {
    serverFarmId: appServicePlan.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'DOCKER|${dockerImage}'
      alwaysOn: true
      appSettings: [
        // https:// prefix added here inside Bicep — pipeline passes URL without it
        { name: 'DOCKER_REGISTRY_SERVER_URL'      
          value: 'https://${containerRegistryUrl}'
        }
        { name: 'DOCKER_REGISTRY_SERVER_USERNAME'
          value: containerRegistryUsername
        }
        { name: 'DOCKER_REGISTRY_SERVER_PASSWORD'
          value: containerRegistryPassword
        }

        { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: appInsights.properties.ConnectionString
        }

        { name: 'ASPNETCORE_URLS'
          value: 'http://+:5000'
        }
        { name: 'WEBSITES_PORT'
          value: '5000'
        }
      ]
    }
  }
}

output appServiceUrl string = 'https://${appService.properties.defaultHostName}'