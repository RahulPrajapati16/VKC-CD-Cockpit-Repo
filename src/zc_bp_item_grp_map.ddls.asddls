@EndUserText.label: 'BP Item Group Mapping - Projection'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true

@UI: {
  headerInfo: {
    typeName: 'BP Item Group Mapping',
    typeNamePlural: 'BP Item Group Mappings',
    title: { type: #STANDARD, value: 'CardCode' },
    description: { value: 'GroupName' }
  }
}
define root view entity ZC_BP_ITEM_GRP_MAP
  provider contract transactional_query
  as projection on ZI_BP_ITEM_GRP_MAP
{
  @UI.facet: [
    {
      id: 'GeneralInfo',
      type: #IDENTIFICATION_REFERENCE,
      label: 'General Information',
      position: 10
    }
  ]

  @UI.lineItem: [{ position: 10 }]
  @UI.identification: [{ position: 10 }]
  @UI.selectionField: [{ position: 10 }]
  key CardCode,

  @UI.lineItem: [{ position: 20 }]
  @UI.identification: [{ position: 20 }]
  @UI.selectionField: [{ position: 20 }]
  key GroupCode,

  @UI.lineItem: [{ position: 30 }]
  @UI.identification: [{ position: 30 }]
  CardName,

  @UI.lineItem: [{ position: 40 }]
  @UI.identification: [{ position: 40 }]
  GroupName,

  @UI.lineItem: [{ position: 50 }]
  @UI.identification: [{ position: 50 }]
  DueDays,

  @UI.lineItem: [{ position: 60 }]
  @UI.identification: [{ position: 60 }]
  IsActive,

  CreatedBy,
  CreatedAt,
  LastChangedBy,
  LastChangedAt,
  LocalLastChanged
}
