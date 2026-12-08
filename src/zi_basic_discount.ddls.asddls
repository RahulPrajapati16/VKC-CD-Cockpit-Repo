@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Basic Discount - Root Entity'
define root view entity ZI_BASIC_DISCOUNT
  as select from zcd_basic_disc
{
  key doc_no             as DocNo,
  key state_code         as StateCode,
  key group_code         as GroupCode,
      from_date          as FromDate,
      to_date            as ToDate,
      group_name         as GroupName,
      discount1          as Discount1,
      discount2          as Discount2,
      discount3          as Discount3,
      discount4          as Discount4,
      discount5          as Discount5,
      discount6          as Discount6,
      discount7          as Discount7,
      discount8          as Discount8,
      discount9          as Discount9,
      discount10         as Discount10,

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
