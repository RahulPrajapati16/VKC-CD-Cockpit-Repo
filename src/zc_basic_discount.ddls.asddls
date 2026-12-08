@EndUserText.label: 'Basic Discount - Projection'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true

@UI: {
  headerInfo: {
    typeName: 'Basic Discount Slab',
    typeNamePlural: 'Basic Discount Slabs',
    title: { type: #STANDARD, value: 'DocNo' }
  }
}
define root view entity ZC_BASIC_DISCOUNT
  provider contract transactional_query
  as projection on ZI_BASIC_DISCOUNT
{
  @UI.lineItem: [{ position: 10 }]
  key DocNo,

  @UI.lineItem: [{ position: 20 }]
  key StateCode,

  @UI.lineItem: [{ position: 30 }]
  key GroupCode,

  @UI.lineItem: [{ position: 40 }]
  FromDate,

  @UI.lineItem: [{ position: 50 }]
  ToDate,

  @UI.lineItem: [{ position: 60 }]
  GroupName,

  @UI.lineItem: [{ position: 70 }]
  Discount1,

  @UI.lineItem: [{ position: 80 }]
  Discount2,

  @UI.lineItem: [{ position: 90 }]
  Discount3,

  @UI.lineItem: [{ position: 100 }]
  Discount4,

  @UI.lineItem: [{ position: 110 }]
  Discount5,

  @UI.lineItem: [{ position: 120 }]
  Discount6,

  @UI.lineItem: [{ position: 130 }]
  Discount7,

  @UI.lineItem: [{ position: 140 }]
  Discount8,

  @UI.lineItem: [{ position: 150 }]
  Discount9,

  @UI.lineItem: [{ position: 160 }]
  Discount10,

  CreatedBy,
  CreatedAt,
  LastChangedBy,
  LastChangedAt,
  LocalLastChanged
}
