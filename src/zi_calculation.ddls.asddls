@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'CDS View For Calculation'
@Metadata.ignorePropagatedAnnotations: true
define view entity zi_calculation
  as select from zcd_settled_vfy as vfy

  association [0..1] to ZI_BASIC_DISC_CALC as calc on  calc.CompanyCode        = vfy.company_code
                                                   and calc.ClearingFiscalYear = vfy.clear_fiscal_year
                                                   and calc.ClearingDocument   = vfy.clearing_document
                                                   and calc.LineFiscalYear     = vfy.line_fiscal_year
                                                   and calc.LineDocument       = vfy.line_document
                                                   and calc.LineItem           = vfy.line_item
{
  key vfy.company_code        as CompanyCode,
  key vfy.clear_fiscal_year   as ClearingFiscalYear,
  key vfy.clearing_document   as ClearingDocument,
  key vfy.line_fiscal_year    as LineFiscalYear,
  key vfy.line_document       as LineDocument,
  key vfy.line_item           as LineItem,
      vfy.customer_code       as CustomerCode,
      vfy.customer_name       as CustomerName,
      vfy.customer_state      as CustomerState,
      vfy.receipt_doc_no      as ReceiptDocNo,
      vfy.manual_reconcil_no  as ManualReconcilationNumber,
      vfy.sales_return_no     as SalesReturnNumber,
      vfy.receipt_settle_date as ReceiptSettlementDate,
      vfy.company_code_curr   as CompanyCodeCurrency,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.receipt_amount      as ReceiptAmount,
      vfy.billing_doc_ref     as BillingDocReferenceDoc,
      vfy.inv_date            as InvDate,
      vfy.due_date            as DueDate,
      vfy.je_type             as JournalEntryType,
      vfy.je_type_name        as JournalEntryTypeName,
      vfy.business_place      as BusinessPlace,
      vfy.inv_doc_no          as InvDocNo,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.inv_amt_before_tax  as InvAmountBeforeTax,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.invoice_amount      as InvoiceAmount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.invoice_balance_amt as InvoiceBalanceAmount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.settled_vs_inv      as SettledAgainstInvoices,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.settled_vs_cn       as SettledAgainstCreditNote,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.je_adjusted         as JournalEntryAdjusted,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.payment_on_account  as PaymentOnAccount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.earlier_on_account  as EarlierOnAccountAdjusted,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.on_account_recon    as OnAccountManualReconciliation,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.sales_return        as SalesReturn,
      vfy.clearing_je         as ClearingJE,
      vfy.last_settle_date    as LastSettlementDate,
      vfy.date_taken_settle   as DateTakenForSettlement,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      vfy.local_last_changed  as LocalLastChanged,


      @Semantics.systemDateTime.createdAt: true
      vfy.verified_at         as VerifiedAt,
      @Semantics.user.createdBy: true
      vfy.verified_by         as VerifiedBy,


      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      //      vfy.basic_discount      as BasicDiscount,
      //      calc.CalculatedBasicDiscount as BasicDiscount,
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
            end               as BasicDiscount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.updated_basic_disc  as UpdatedBasicDiscount,
      vfy.is_verified         as IsVerified,
      vfy.is_manual_basic     as IsManualBasic,
      vfy.is_manual_vfy       as IsManualVerified,


      vfy.cluster_grp         as ClusterGrp,
      vfy.manual_cluster      as ManualCluster,
      vfy.is_cluster_changed  as IsClusterChanged,
      vfy.is_cluster_vfy      as IsClusterVerified,


      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.add_discount        as AddDiscount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      vfy.manual_add_discount as ManualAddDiscount,
      vfy.is_manual_add       as IsManualAdd,
      vfy.is_add_vfy          as IsAddVerified,


      vfy.cd_doc_no           as CdDocNo,
      vfy.cd_fiscal_year      as CdFiscalYear,
      vfy.cd_posting_date     as CdPostingDate,
      vfy.cd_status           as CdStatus
}
