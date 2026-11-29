@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'BP Item Group Mapping - Root Entity'
define root view entity ZI_BP_ITEM_GRP_MAP
  as select from zcd_bp_grp_map

{
  key card_code          as CardCode,  //Customer
  key group_code         as GroupCode, //Material Group
      card_name          as CardName,
      group_name         as GroupName,
      due_days           as DueDays,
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


//  as select from Zconnect_bp_stnd
//{
//  key Card_Code        as CardCode,  //Customer
//  key Group_Code       as GroupCode, //Material Group
//      Card_Name        as CardName,
//      Group_Name       as GroupName,
//      Due_Days         as DueDays,
//      Is_Active        as IsActive,
//
//      @Semantics.user.createdBy: true
//      CreatedBy        as CreatedBy,
//      @Semantics.systemDateTime.createdAt: true
//      CreatedAt        as CreatedAt,
//      @Semantics.user.localInstanceLastChangedBy: true
//      LastChangedBy    as LastChangedBy,
//      @Semantics.systemDateTime.lastChangedAt: true
//      LastChangedAt    as LastChangedAt,
//      @Semantics.systemDateTime.localInstanceLastChangedAt: true
//      LocalLastChanged as LocalLastChanged
//}
