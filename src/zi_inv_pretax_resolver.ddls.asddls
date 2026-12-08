@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Invoice Pre-Tax Base Amount & GST Resolver'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.usageType:{
  serviceQuality: #X,
  sizeCategory: #S,
  dataClass: #MIXED
}
define view entity ZI_INV_PRETAX_RESOLVER
  as select from zcd_settled_vfy as vfy
{
  key vfy.company_code      as CompanyCode,
  key vfy.clear_fiscal_year as ClearingFiscalYear,
  key vfy.clearing_document as ClearingDocument,
  key vfy.line_fiscal_year  as LineFiscalYear,
  key vfy.line_document     as LineDocument,
  key vfy.line_item         as LineItem,

      vfy.company_code_curr as CompanyCodeCurrency,

      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.invoice_amount    as TotalInvoiceAmount,

      // 1. Base Amount (Pre-Tax) = (Total Amount * 100) / 105
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      ////////////////////////////////////////////////////////////////
      //      case
      //      when vfy.sales_return_no is not initial
      //      then
      //        cast(
      //            (
      //                cast(
      //                    coalesce(
      //                        vfy.invoice_balance_amt,
      //                        cast( 0 as abap.curr(13,2) )  // add on 21/11/2026
      //                    )
      //                    as abap.dec(17,4)
      //                )
      //                * cast( 100 as abap.dec(5,2) )
      //            )
      //            / cast( 105 as abap.dec(5,2) )
      //            as abap.curr(13,2)
      //        )
      //      else                                      // Changed on 25/11/2026 for 3900081743 invoice amount RP
      //        cast(
      //            (
      //                cast(
      //                    coalesce(
      //                        vfy.invoice_amount,
      //                        cast( 0 as abap.curr(13,2) )
      //                    )
      //                    as abap.dec(17,4)
      //                )
      //                * cast( 100 as abap.dec(5,2) )
      //            )
      //            / cast( 105 as abap.dec(5,2) )
      //            as abap.curr(13,2)
      //        )
      //      end                   as ResolvedPreTaxAmount,



      case
        when vfy.sales_return_no is not initial
         and vfy.invoice_balance_amt is not null and vfy.invoice_balance_amt > 0
          then cast( vfy.invoice_balance_amt as abap.curr(13,2) )
        when ( vfy.sales_return > 0 or vfy.settled_vs_cn > 0 )
         and vfy.inv_amt_before_tax is not null and vfy.inv_amt_before_tax > 0
         and vfy.invoice_amount is not null and vfy.invoice_amount > 0
          then cast(
            cast( vfy.inv_amt_before_tax as abap.dec(17,4) )
            - (
              cast( case when vfy.sales_return > 0 then vfy.sales_return else vfy.settled_vs_cn end as abap.dec(17,4) )
              * cast( vfy.inv_amt_before_tax as abap.dec(17,4) )
              / cast( vfy.invoice_amount as abap.dec(17,4) )
            )
            as abap.curr(13,2)
          )
        when vfy.inv_amt_before_tax is not null and vfy.inv_amt_before_tax > 0
          then cast( vfy.inv_amt_before_tax as abap.curr(13,2) )
        else
          cast(
            (
              cast( coalesce( vfy.invoice_amount, cast( 0 as abap.curr(13,2) ) ) as abap.dec(17,4) )
              * cast( 100 as abap.dec(5,2) )
            ) / cast( 105 as abap.dec(5,2) )
            as abap.curr(13,2)
          )
      end                   as ResolvedPreTaxAmount,



      // 2. GST Amount = Total Amount - Base Amount
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      cast(
        cast( coalesce( vfy.invoice_amount, cast( 0 as abap.curr( 13, 2 ) ) ) as abap.dec( 17, 4 ) )
        -
        (
          (
            cast( coalesce( vfy.invoice_amount, cast( 0 as abap.curr( 13, 2 ) ) ) as abap.dec( 17, 4 ) )
            * cast( 100 as abap.dec( 5, 2 ) )
          ) / cast( 105 as abap.dec( 5, 2 ) )
        )
        as abap.curr( 13, 2 )
      )                     as CalculatedGstAmount
}
