@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'CDS View for Standard Payment Term'
@Metadata.ignorePropagatedAnnotations: true
define view entity zi_stnd_pay_term
  as select distinct from I_BillingDocument              as BD

    left outer join       I_BillingDocumentItem          as BI   on  BI.BillingDocument           = BD.BillingDocument
                                                                 and BI.BillingDocumentItem       = '000010'
                                                                 and BI.SalesDocumentItemCategory = 'TAN'

    left outer join       I_BillingDocumentItemPrcgElmnt as prcd on prcd.BillingDocument = BD.BillingDocument
                                                                 and(
                                                                   prcd.ConditionType    = 'ZDI1'
                                                                   or prcd.ConditionType = 'ZHID'
                                                                 )

    left outer join       I_Customer                     as C    on C.Customer = BI.PayerParty

    left outer join       I_ProductGroupText_2           as PG   on  PG.ProductGroup = BI.ProductGroup
                                                                 and PG.Language     = $session.system_language

    left outer join       I_PaymentTermsConditions       as PT   on PT.PaymentTerms = BD.CustomerPaymentTerms

  /////////////////////// For Due Days 18/11/2026 //////////////////////////////
    left outer join       ZI_BP_ITEM_GRP_MAP             as bp   on  bp.CardCode  = BI.PayerParty
                                                                 and bp.GroupCode = BI.MaterialGroup
                                                                 and bp.IsActive  = 'X'
  //////////////////////////////////////////////////////////////////////////////

  ///////////////// For BAsic Discount Applicable Field 08/12/2026 /////////////
    left outer join       I_SalesDocument                as SD   on SD.SalesDocument = BI.SalesDocument
  //////////////////////////////////////////////////////////////////////////////

  /////////////////////// For Customer Group Field 09/12/2026 //////////////////
    left outer join       I_CustomerSalesArea            as CSA  on  CSA.Customer            = SD.SoldToParty
                                                                 and CSA.SalesOrganization   = SD.SalesOrganization
                                                                 and CSA.DistributionChannel = SD.DistributionChannel
                                                                 and CSA.Division            = SD.OrganizationDivision

    left outer join       I_CustomerGroupText            as CGT  on  CGT.CustomerGroup = CSA.CustomerGroup
                                                                 and CGT.Language      = $session.system_language
  //////////////////////////////////////////////////////////////////////////////

{
  key BD.BillingDocument,
  key BI.BillingDocumentItem,


  key BI.PayerParty                 as CardCode,
  key BI.MaterialGroup              as GroupCode,
      C.CustomerName                as CardName,
      PG.ProductGroupName           as GroupName,

      /////////////////////////////////////////////////////
      case
        when bp.DueDays is not initial
          then bp.DueDays
        else
          cast(PT.CashDiscount1Days as abap.int4)      //For Due Days 18/11/2026
      end                           as DueDays,

      //      PT.CashDiscount1Days as DueDays
      ///////////////////////////////////////////////////////

      cast('X' as abap.char(1))     as IsActive,
      PT.PaymentTerms,

      BD.CustomerPaymentTerms,
      PT.CashDiscount2Days,
      PT.NetPaymentDays             as PaymentDays,

      @Semantics.amount.currencyCode: 'TransactionCurrency'
      sum(prcd.ConditionAmount)     as Inv_Discount,
      prcd.TransactionCurrency      as TransactionCurrency,

      ////// For BAsic Discount Applicable Field 08/12/2026 //////
      BI.SalesDocument              as SalesDocument,
      SD.YY1_BasicDiscountApply_SDH as BasicDiscApply,
      //////////////////////////////////////////////////////////////////////////////

      ///////////////////// For Customer Group Field 09/12/2026 ////////////////////
      CSA.CustomerGroup             as CustomerGroup,
      CGT.CustomerGroupName         as CustomerGroupName
      //////////////////////////////////////////////////////////////////////////////

}
group by
  BD.BillingDocument,
  BI.BillingDocumentItem,
  BI.PayerParty,
  BI.MaterialGroup,
  C.CustomerName,
  PG.ProductGroupName,
  bp.DueDays,
  PT.CashDiscount1Days,
  PT.PaymentTerms,
  BD.CustomerPaymentTerms,
  PT.CashDiscount2Days,
  PT.NetPaymentDays,
  prcd.TransactionCurrency,
  BI.SalesDocument,
  SD.YY1_BasicDiscountApply_SDH,
  CSA.CustomerGroup,
  CGT.CustomerGroupName
