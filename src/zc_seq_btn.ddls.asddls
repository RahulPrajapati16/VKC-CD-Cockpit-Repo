@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Sequence Button Config - Projection'
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZC_SEQ_BTN
  provider contract transactional_query
  as projection on ZI_SEQ_BTN
{
  key BtnId,
      SeqNum,
      BtnName,
      BtnDesc,
      IsActive,
      CreatedBy,
      CreatedAt,
      LastChangedBy,
      LastChangedAt,
      LocalLastChanged
}
