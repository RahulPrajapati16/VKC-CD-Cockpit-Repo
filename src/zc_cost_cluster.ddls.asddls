@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Cost Center Cluster Mapping - Projection'
@Metadata.ignorePropagatedAnnotations: true

@UI: {
  headerInfo: {
    typeName: 'Cost Center Cluster Mapping',
    typeNamePlural: 'Cost Center Cluster Mappings',
    title: { type: #STANDARD, value: 'CostCenter' }
  }
}
define root view entity ZC_COST_CLUSTER
  provider contract transactional_query
  as projection on ZI_COST_CLUSTER
{
  @UI.lineItem: [{ position: 10 }]
  key CostCenter,

  @UI.lineItem: [{ position: 20 }]
  key ClusterCode,

  @UI.lineItem: [{ position: 30 }]
  CostCenterDesc,

  @UI.lineItem: [{ position: 40 }]
  ClusterName,

  @UI.lineItem: [{ position: 50 }]
  FromDate,

  @UI.lineItem: [{ position: 60 }]
  ToDate,

  @UI.lineItem: [{ position: 70 }]
  IsActive,

  CreatedBy,
  CreatedAt,
  LastChangedBy,
  LastChangedAt,
  LocalLastChanged
}
