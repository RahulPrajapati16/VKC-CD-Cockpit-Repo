@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Buffer Days - Root Entity'
define root view entity ZI_BUFFER_DAYS
  as select from zcd_buffer_days
{
  key doc_no             as DocNo,
      from_date          as FromDate,
      to_date            as ToDate,
      buffer_day1        as BufferDay1,
      buffer_day2        as BufferDay2,
      buffer_day3        as BufferDay3,
      buffer_day4        as BufferDay4,
      buffer_day5        as BufferDay5,
      buffer_day6        as BufferDay6,
      buffer_day7        as BufferDay7,
      buffer_day8        as BufferDay8,
      buffer_day9        as BufferDay9,
      buffer_day10       as BufferDay10,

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
