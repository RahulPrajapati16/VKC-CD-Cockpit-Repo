@EndUserText.label: 'Buffer Days - Projection'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true

@UI: {
  headerInfo: {
    typeName: 'Buffer Day Setup',
    typeNamePlural: 'Buffer Days Setup',
    title: { type: #STANDARD, value: 'DocNo' }
  }
}
define root view entity ZC_BUFFER_DAYS
  provider contract transactional_query
  as projection on ZI_BUFFER_DAYS
{
  @UI.lineItem: [{ position: 10 }]
  key DocNo,

  @UI.lineItem: [{ position: 20 }]
  FromDate,

  @UI.lineItem: [{ position: 30 }]
  ToDate,

  @UI.lineItem: [{ position: 40 }]
  BufferDay1,

  @UI.lineItem: [{ position: 50 }]
  BufferDay2,

  @UI.lineItem: [{ position: 60 }]
  BufferDay3,

  @UI.lineItem: [{ position: 70 }]
  BufferDay4,

  @UI.lineItem: [{ position: 80 }]
  BufferDay5,

  CreatedBy,
  CreatedAt,
  LastChangedBy,
  LastChangedAt,
  LocalLastChanged
}
