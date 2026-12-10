// Alertas: exclusão de VM no grupo de recursos (Activity Log) e CPU alta na VM (métrica).
param prefix string
param vmId string
param actionGroupId string
param tags object

resource vmDeleted 'Microsoft.Insights/activityLogAlerts@2020-10-01' = {
  name: 'alert-${prefix}-vm-excluida'
  location: 'global'
  tags: tags
  properties: {
    description: 'Uma VM foi excluída neste grupo de recursos.'
    enabled: true
    scopes: [
      resourceGroup().id
    ]
    condition: {
      allOf: [
        {
          field: 'category'
          equals: 'Administrative'
        }
        {
          field: 'operationName'
          equals: 'Microsoft.Compute/virtualMachines/delete'
        }
      ]
    }
    actions: {
      actionGroups: [
        {
          actionGroupId: actionGroupId
        }
      ]
    }
  }
}

resource cpuHigh 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-${prefix}-cpu-alta'
  location: 'global'
  tags: tags
  properties: {
    description: 'CPU média acima de 80% por 5 minutos.'
    severity: 2
    enabled: true
    scopes: [
      vmId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'cpu'
          criterionType: 'StaticThresholdCriterion'
          metricNamespace: 'Microsoft.Compute/virtualMachines'
          metricName: 'Percentage CPU'
          operator: 'GreaterThan'
          threshold: 80
          timeAggregation: 'Average'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroupId
      }
    ]
  }
}
