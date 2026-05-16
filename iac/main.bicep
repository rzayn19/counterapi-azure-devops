param location string           // Azure region e.g. westeurope
param environmentName string    // e.g. dev, staging, prod
param dockerImage string        // e.g. myregistry.azurecr.io/counterapi:$(Build.BuildId)
param dockerRegistryUrl string  // e.g. https://myregistry.azurecr.io
param dockerRegistryUsername string

@secure()                        // marked secure — Azure will never log this value
param dockerRegistryPassword string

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
    reserved: true
  }
}

resource appService 'Microsoft.Web/sites@2023-01-01' = {
  name: 'counterapi-${environmentName}'
  location: location
  properties: {
    serverFarmId: appServicePlan.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'DOCKER|${dockerImage}'  // updated by CD pipeline on every release
      alwaysOn: true
      appSettings: [
        // Docker registry credentials — so App Service can pull the image from ACR
        { name: 'DOCKER_REGISTRY_SERVER_URL'      value: dockerRegistryUrl }
        { name: 'DOCKER_REGISTRY_SERVER_USERNAME' value: dockerRegistryUsername }
        { name: 'DOCKER_REGISTRY_SERVER_PASSWORD' value: dockerRegistryPassword }

        // Application Insights — wires the app to the monitoring resource above
        { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING' value: appInsights.properties.ConnectionString }

        // Port config — must match EXPOSE 5000 in the Dockerfile
        { name: 'ASPNETCORE_URLS' value: 'http://+:5000' }
        { name: 'WEBSITES_PORT'   value: '5000' }
      ]
    }
  }
}

output appServiceUrl string = 'https://${appService.properties.defaultHostName}'
