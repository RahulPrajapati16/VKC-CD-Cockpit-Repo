@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Additional Discount - Root Entity'
define root view entity ZI_ADDL_DISCOUNT
  as select from zcd_addl_disc
{
  key doc_no             as DocNo,
  key card_code          as CardCode,
  key group_code         as GroupCode,
      from_date          as FromDate,
      to_date            as ToDate,
      buffer_day1        as BufferDay1,
      buffer_day2        as BufferDay2,
      buffer_day3        as BufferDay3,
      buffer_day4        as BufferDay4,
      buffer_day5        as BufferDay5,
      discount1          as Discount1,
      discount2          as Discount2,
      discount3          as Discount3,
      discount4          as Discount4,
      discount5          as Discount5,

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
