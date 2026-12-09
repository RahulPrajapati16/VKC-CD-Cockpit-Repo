@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Verified Settled Invoices - Root'
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZI_SETTLED_VFY
  as select distinct from zcd_settled_vfy as vfy
  
//  left outer join I_BillingDocument AS BD ON BD.BillingDocument = VFY.sales_return_no

  association [0..1] to ZI_BASIC_DISC_CALC as calc on  calc.CompanyCode        = vfy.company_code
                                                   and calc.ClearingFiscalYear = vfy.clear_fiscal_year
                                                   and calc.ClearingDocument   = vfy.clearing_document
                                                   and calc.LineFiscalYear     = vfy.line_fiscal_year
                                                   and calc.LineDocument       = vfy.line_document
                                                   and calc.LineItem           = vfy.line_item

//  // 1. Join to get customer DueDays from BP Item Group Map
//  association [0..1] to ZI_BP_ITEM_GRP_MAP as bp   on  bp.CardCode = vfy.customer_code
//                                                   and bp.IsActive = 'X'

  association [0..1] to ZI_INV_PRETAX_RESOLVER as pretax
    on  pretax.CompanyCode        = vfy.company_code
    and pretax.ClearingFiscalYear = vfy.clear_fiscal_year
    and pretax.ClearingDocument   = vfy.clearing_document
    and pretax.LineFiscalYear     = vfy.line_fiscal_year
    and pretax.LineDocument       = vfy.line_document
    and pretax.LineItem           = vfy.line_item

{
  key vfy.company_code                               as CompanyCode,
  key vfy.clear_fiscal_year                          as ClearingFiscalYear,
  key vfy.clearing_document                          as ClearingDocument,
  key vfy.line_fiscal_year                           as LineFiscalYear,
  key vfy.line_document                              as LineDocument,
  key vfy.line_item                                  as LineItem,
      vfy.customer_code                              as CustomerCode,
      vfy.customer_name                              as CustomerName,
      vfy.customer_state                             as CustomerState,
      vfy.receipt_doc_no                             as ReceiptDocNo,
      vfy.manual_reconcil_no                         as ManualReconcilationNumber,
      vfy.sales_return_no                            as SalesReturnNumber,
      vfy.receipt_settle_date                        as ReceiptSettlementDate,
      vfy.company_code_curr                          as CompanyCodeCurrency,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.receipt_amount                             as ReceiptAmount,
      vfy.billing_doc_ref                            as BillingDocReferenceDoc,
      vfy.inv_date                                   as InvDate,

//////////////////// Due Date Form Standard Database ///////////////////////////
      coalesce( calc.ComputedDueDate, vfy.due_date ) as DueDate,
//      vfy.due_date                                   as DueDate,
////////////////////////////////////////////////////////////////////////////////

      // 1. User-entered Add Days
      vfy.manual_due_days                            as ManualDueDays,

      // 2. Manual Due Date = Base Due Date + Add Days
      case
        when vfy.manual_due_days is not null and vfy.manual_due_days <> 0
          then dats_add_days( coalesce( calc.ComputedDueDate, vfy.due_date ), vfy.manual_due_days, 'NULL' )
        when vfy.manual_due_date is not null and vfy.manual_due_date <> '00000000'
          then vfy.manual_due_date
        else coalesce( calc.ComputedDueDate, vfy.due_date )
      end                                            as ManualDueDate,

      // 3. Calculated Days = Settlement Date - Manual Due Date (Null & '00000000' Safe)
      case
        when (
          case
            when vfy.manual_due_days is not null and vfy.manual_due_days <> 0
              then dats_add_days( coalesce( calc.ComputedDueDate, vfy.due_date ), vfy.manual_due_days, 'NULL' )
            when vfy.manual_due_date is not null and vfy.manual_due_date <> '00000000'
              then vfy.manual_due_date
            else coalesce( calc.ComputedDueDate, vfy.due_date )
          end ) is null
        or (
          case
            when vfy.manual_due_days is not null and vfy.manual_due_days <> 0
              then dats_add_days( coalesce( calc.ComputedDueDate, vfy.due_date ), vfy.manual_due_days, 'NULL' )
            when vfy.manual_due_date is not null and vfy.manual_due_date <> '00000000'
              then vfy.manual_due_date
            else coalesce( calc.ComputedDueDate, vfy.due_date )
          end
        ) = '00000000'
          then 0

        when vfy.last_settle_date is not null and vfy.last_settle_date <> '00000000'
          then dats_days_between(
                 case
                   when vfy.manual_due_days is not null and vfy.manual_due_days <> 0
                     then dats_add_days( coalesce( calc.ComputedDueDate, vfy.due_date ), vfy.manual_due_days, 'NULL' )
                   when vfy.manual_due_date is not null and vfy.manual_due_date <> '00000000'
                     then vfy.manual_due_date
                   else coalesce( calc.ComputedDueDate, vfy.due_date )
                 end,
                 vfy.last_settle_date
               )

        when vfy.date_taken_settle is not null and vfy.date_taken_settle <> '00000000'
          then dats_days_between(
                 case
                   when vfy.manual_due_days is not null and vfy.manual_due_days <> 0
                     then dats_add_days( coalesce( calc.ComputedDueDate, vfy.due_date ), vfy.manual_due_days, 'NULL' )
                   when vfy.manual_due_date is not null and vfy.manual_due_date <> '00000000'
                     then vfy.manual_due_date
                   else coalesce( calc.ComputedDueDate, vfy.due_date )
                 end,
                 vfy.date_taken_settle
               )

        when vfy.receipt_settle_date is not null and vfy.receipt_settle_date <> '00000000'
          then dats_days_between(
                 case
                   when vfy.manual_due_days is not null and vfy.manual_due_days <> 0
                     then dats_add_days( coalesce( calc.ComputedDueDate, vfy.due_date ), vfy.manual_due_days, 'NULL' )
                   when vfy.manual_due_date is not null and vfy.manual_due_date <> '00000000'
                     then vfy.manual_due_date
                   else coalesce( calc.ComputedDueDate, vfy.due_date )
                 end,
                 vfy.receipt_settle_date
               )

        else 0
      end                                            as ManualDaysDiff,

      // 4. Calculated Discount % strictly from Calculated Days Slabs (S1..S4)
      cast(
        case
          when $projection.ManualDaysDiff >= -9999 and $projection.ManualDaysDiff <= -10
            then cast( 3.50 as abap.dec( 5, 2 ) )
          when $projection.ManualDaysDiff >= -9    and $projection.ManualDaysDiff <= 0
            then cast( 3.00 as abap.dec( 5, 2 ) )
          when $projection.ManualDaysDiff >= 1     and $projection.ManualDaysDiff <= 5
            then cast( 2.50 as abap.dec( 5, 2 ) )
          when $projection.ManualDaysDiff >= 6     and $projection.ManualDaysDiff <= 10
            then cast( 2.00 as abap.dec( 5, 2 ) )
          else cast( 0.00 as abap.dec( 5, 2 ) )
        end as abap.dec( 5, 2 )
      )                                              as ManualDiscountPercent,

      // 5. Calculated Discount Amount = InvAmountBeforeTax * (ManualDiscountPercent / 100)
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      cast(
        (
          cast(
            coalesce(
              cast( pretax.ResolvedPreTaxAmount as abap.dec( 17, 4 ) ),
              case
                when cast( vfy.inv_amt_before_tax as abap.dec( 17, 4 ) ) > 0
                  then cast( vfy.inv_amt_before_tax as abap.dec( 17, 4 ) )
                else
                  (
                    coalesce( cast( vfy.invoice_amount as abap.dec( 17, 4 ) ), cast( 0 as abap.dec( 17, 4 ) ) )
                    * cast( 100 as abap.dec( 5, 2 ) )
                  ) / cast( 105 as abap.dec( 5, 2 ) )
              end
            ) as abap.dec( 17, 4 )
          )
          *
          $projection.ManualDiscountPercent
        ) / 100
        as abap.dec( 15, 2 )
      )                                              as ManualDiscountAmount,

      vfy.je_type                                    as JournalEntryType,
      vfy.je_type_name                               as JournalEntryTypeName,
      vfy.business_place                             as BusinessPlace,
      vfy.manual_business_place                      as ManualBusinessPlace,
      vfy.inv_doc_no                                 as InvDocNo,
      
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'     
//      coalesce( pretax.ResolvedPreTaxAmount, coalesce( vfy.inv_amt_before_tax, vfy.invoice_amount ) ) as InvAmountBeforeTax,
      vfy.inv_amt_before_tax                         as InvAmountBeforeTax,
      
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.invoice_amount                             as InvoiceAmount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.invoice_balance_amt                        as InvoiceBalanceAmount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.settled_vs_inv                             as SettledAgainstInvoices,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.settled_vs_cn                              as SettledAgainstCreditNote,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.je_adjusted                                as JournalEntryAdjusted,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.payment_on_account                         as PaymentOnAccount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.earlier_on_account                         as EarlierOnAccountAdjusted,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.on_account_recon                           as OnAccountManualReconciliation,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.sales_return                               as SalesReturn,
      vfy.clearing_je                                as ClearingJE,
      vfy.last_settle_date                           as LastSettlementDate,
      vfy.date_taken_settle                          as DateTakenForSettlement,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      vfy.local_last_changed                         as LocalLastChanged,

      @Semantics.systemDateTime.createdAt: true
      vfy.verified_at                                as VerifiedAt,
      @Semantics.user.createdBy: true
      vfy.verified_by                                as VerifiedBy,

      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      case
        when vfy.basic_discount > 0 then vfy.basic_discount
        else
          cast(
            ( cast( calc.BaseAmount as abap.dec( 15, 2 ) ) *
              cast(
                case
                  when ( calc.RawDaysDiff - calc.BufferDays ) <= 1  then calc.MaxDiscount1
                  when ( calc.RawDaysDiff - calc.BufferDays ) <= 7  then calc.MaxDiscount2
                  when ( calc.RawDaysDiff - calc.BufferDays ) <= 15 then calc.MaxDiscount3
                  when ( calc.RawDaysDiff - calc.BufferDays ) <= 30 then calc.MaxDiscount4
                  when ( calc.RawDaysDiff - calc.BufferDays ) <= 45 then calc.MaxDiscount5
                  else cast( 0 as abap.dec( 5, 2 ) )
                end as abap.dec( 5, 2 )
              )
            ) / 100 as abap.curr( 13, 2 )
          )
      end                                            as BasicDiscount,

      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.updated_basic_disc                         as UpdatedBasicDiscount,
      vfy.is_verified                                as IsVerified,
      vfy.is_manual_basic                            as IsManualBasic,
      vfy.is_manual_vfy                              as IsManualVerified,

      vfy.cluster_grp                                as ClusterGrp,
      vfy.manual_cluster                             as ManualCluster,
      vfy.is_cluster_changed                         as IsClusterChanged,
      vfy.is_cluster_vfy                             as IsClusterVerified,

      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.add_discount                               as AddDiscount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.manual_add_discount                        as ManualAddDiscount,
      vfy.is_manual_add                              as IsManualAdd,
      vfy.is_add_vfy                                 as IsAddVerified,

      vfy.cd_doc_no                                  as CdDocNo,
      vfy.cd_fiscal_year                             as CdFiscalYear,
      vfy.cd_posting_date                            as CdPostingDate,
      vfy.cd_status                                  as CdStatus,
      
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      case
        when vfy.sales_return_no is not initial
         and vfy.invoice_balance_amt is not null and vfy.invoice_balance_amt > 0
          then vfy.invoice_balance_amt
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
            as abap.curr(15,2)
          )
        else vfy.inv_amt_before_tax
      end                                            as disc_app_amt,
      
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.inv_discount                               as inv_discount,
      
      cast(
    (
        cast(
            (
                cast(
                    coalesce(
                        cast(
                            pretax.ResolvedPreTaxAmount
                            as abap.dec(17,4)
                        ),
                        case
                            when cast(
                                vfy.inv_amt_before_tax
                                as abap.dec(17,4)
                            ) > 0
                            then cast(
                                vfy.inv_amt_before_tax
                                as abap.dec(17,4)
                            )
                            else cast(
                                (
                                    coalesce(
                                        cast(
                                            vfy.invoice_amount
                                            as abap.dec(17,4)
                                        ),
                                        cast(0 as abap.dec(17,4))
                                    )
                                    * cast(100 as abap.dec(5,2))
                                )
                                / cast(105 as abap.dec(5,2))
                                as abap.dec(17,4)
                            )
                        end
                    )
                    as abap.dec(17,4)
                )
                *
                cast(
                    $projection.ManualDiscountPercent
                    as abap.dec(5,2)
                )
            )
            / cast(100 as abap.dec(5,2))
            as abap.dec(15,2)
        )
        + cast(vfy.add_discount as abap.dec(15,2))
        + cast(vfy.manual_add_discount as abap.dec(15,2))
    )
    as abap.dec(15,2)
) as TotalDiscount
}
