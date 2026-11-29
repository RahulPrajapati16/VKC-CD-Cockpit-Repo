@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Cost Center Cluster Mapping - Root Entity'
define root view entity ZI_COST_CLUSTER
  as select from zcd_cost_cluster
{
  key cost_center        as CostCenter,
  key cluster_code       as ClusterCode,
      cost_center_desc   as CostCenterDesc,
      cluster_name       as ClusterName,
      from_date          as FromDate,
      to_date            as ToDate,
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
