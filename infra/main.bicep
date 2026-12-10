// Monitoramento de VM no Azure como código.
// Cria o grupo de recursos, o workspace do Log Analytics, a VM com Azure Monitor Agent,
// os alertas (exclusão de VM e CPU alta) e envia o Activity Log da assinatura ao workspace.
targetScope = 'subscription'

@description('Prefixo dos nomes dos recursos (3 a 12 letras minúsculas ou números).')
@minLength(3)
@maxLength(12)
param prefix string = 'vmmonlab'

@description('Região dos recursos.')
param location string = 'brazilsouth'

@description('Usuário administrador da VM Linux.')
param adminUsername string = 'azureuser'

@description('Chave pública SSH do administrador (a VM não aceita senha).')
param adminPublicKey string

@description('Tamanho da VM.')
param vmSize string = 'Standard_B2s'

@description('E-mail que recebe os alertas.')
param alertEmail string

@description('Retenção do Log Analytics, em dias.')
@minValue(30)
@maxValue(730)
param retentionInDays int = 30

@description('Envia o Activity Log da assinatura ao workspace (necessário para as consultas de exclusão).')
param sendActivityLog bool = true

var rgName = 'rg-${prefix}'
var tags = {
  projeto: 'azure-vm-monitoring-iac'
  ambiente: 'laboratorio'
}

resource rg 'Microsoft.Resources/resourceGroups@2022-09-01' = {
  name: rgName
  location: location
  tags: tags
}

module core 'modules/monitoring-core.bicep' = {
  scope: rg
  name: 'monitoring-core'
  params: {
    prefix: prefix
    location: location
    alertEmail: alertEmail
    retentionInDays: retentionInDays
    tags: tags
  }
}

module vm 'modules/vm.bicep' = {
  scope: rg
  name: 'vm'
  params: {
    prefix: prefix
    location: location
    adminUsername: adminUsername
    adminPublicKey: adminPublicKey
    vmSize: vmSize
    dataCollectionRuleId: core.outputs.dataCollectionRuleId
    tags: tags
  }
}

module alerts 'modules/alerts.bicep' = {
  scope: rg
  name: 'alerts'
  params: {
    prefix: prefix
    vmId: vm.outputs.vmId
    actionGroupId: core.outputs.actionGroupId
    tags: tags
  }
}

// Activity Log da assinatura -> Log Analytics (tabela AzureActivity)
resource activityLog 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (sendActivityLog) {
  name: 'activitylog-to-${prefix}'
  properties: {
    workspaceId: core.outputs.workspaceId
    logs: [for c in [
      'Administrative'
      'Security'
      'Alert'
      'Policy'
      'ServiceHealth'
      'ResourceHealth'
    ]: {
      category: c
      enabled: true
    }]
  }
}

output resourceGroupName string = rg.name
output workspaceName string = core.outputs.workspaceName
output vmName string = vm.outputs.vmName
