@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Sequence Button Config - Root Entity'
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZI_SEQ_BTN
  as select from zcd_seq_btn
{
  key btn_id             as BtnId,
      seq_num            as SeqNum,
      btn_name           as BtnName,
      btn_desc           as BtnDesc,
      is_active          as IsActive,

      @Semantics.user.createdBy: true
      created_by         as CreatedBy,
      @Semantics.systemDateTime.createdAt: true
      created_at         as CreatedAt,
      @Semantics.user.localInstanceLastChangedBy: true
      last_changed_by    as LastChangedBy,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at    as LastChangedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed as LocalLastChanged
}
