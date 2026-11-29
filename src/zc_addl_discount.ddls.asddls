@EndUserText.label: 'Additional Discount - Projection'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true

@UI: {
  headerInfo: {
    typeName: 'Additional Discount',
    typeNamePlural: 'Additional Discounts',
    title: { type: #STANDARD, value: 'DocNo' }
  }
}
define root view entity ZC_ADDL_DISCOUNT
  provider contract transactional_query
  as projection on ZI_ADDL_DISCOUNT
{
  @UI.lineItem: [{ position: 10 }]
  key DocNo,

  @UI.lineItem: [{ position: 20 }]
  key CardCode,

  @UI.lineItem: [{ position: 30 }]
  key GroupCode,

  @UI.lineItem: [{ position: 40 }]
  FromDate,

  @UI.lineItem: [{ position: 50 }]
  ToDate,

  @UI.lineItem: [{ position: 60 }]
  BufferDay1,

  @UI.lineItem: [{ position: 70 }]
  BufferDay2,

  @UI.lineItem: [{ position: 80 }]
  BufferDay3,

  @UI.lineItem: [{ position: 90 }]
  BufferDay4,

  @UI.lineItem: [{ position: 100 }]
  BufferDay5,

  @UI.lineItem: [{ position: 110 }]
  Discount1,

  @UI.lineItem: [{ position: 120 }]
  Discount2,

  @UI.lineItem: [{ position: 130 }]
  Discount3,

  @UI.lineItem: [{ position: 140 }]
  Discount4,

  @UI.lineItem: [{ position: 150 }]
  Discount5,

  CreatedBy,
  CreatedAt,
  LastChangedBy,
  LastChangedAt,
  LocalLastChanged
}
