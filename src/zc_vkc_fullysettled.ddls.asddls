@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'VKC - Fully settled invoices'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZC_VKC_FullySettled
  //  as select from    ZC_VKC_Settlement as S
  //    left outer join ZI_SETTLED_VFY    as V on  V.CompanyCode        = S.CompanyCode
  //                                           and V.ClearingFiscalYear = S.ClearingFiscalYear
  //                                           and V.ClearingDocument   = S.ClearingDocument
  //                                           and V.LineFiscalYear     = S.LineFiscalYear
  //                                           and V.LineDocument       = S.LineDocument
  //                                           and V.LineItem           = S.LineItem
  //
  //    left outer join I_BillingDocument as B on B.BillingDocument = S.BillingDocReferenceDoc
  //
  //{
  //  key S.CompanyCode,
  //  key S.ClearingFiscalYear,
  //  key S.ClearingDocument,
  //  key S.LineFiscalYear,
  //  key S.LineDocument,
  //  key S.LineItem,
  //
  //      // Directly expose the verified indicator from database
  //      //      case when V.is_verified = 'X' then 'X' else '' end as IsVerified,
  //
  //      V.IsVerified,
  //      V.IsManualBasic,
  //      V.IsManualVerified,
  //
  //      @EndUserText.label: 'Customer Code'
  //      S.CustomerCode,
  //      @EndUserText.label: 'Customer Name'
  //      S.CustomerName,
  //      @EndUserText.label: 'Customer State'
  //      S.CustomerState,
  //      @EndUserText.label: 'Receipt Doc No'
  //      S.ReceiptDocNo,
  //      @EndUserText.label: 'Manual Reconcilation Number'
  //      S.ManualReconcilationNumber,
  //      @EndUserText.label: 'Sales Return Number'
  //      S.SalesReturnNumber,
  //      @EndUserText.label: 'Receipt/Settlement Date'
  //      S.ReceiptSettlementDate,
  //      S.CompanyCodeCurrency,
  //      @EndUserText.label: 'Receipt Amount'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.ReceiptAmount,
  //      @EndUserText.label: 'Billing Doc/Reference Doc'
  //      S.BillingDocReferenceDoc,
  //      @EndUserText.label: 'Document Date'
  //      S.InvDate,
  //      @EndUserText.label: 'Due Date'
  //      S.DueDate,
  //      @EndUserText.label: 'Journal Entry Type'
  //      S.JournalEntryType,
  //      @EndUserText.label: 'Journal Entry Type Name'
  //      S.JournalEntryTypeName,
  //      @EndUserText.label: 'Business Place'
  //      S.BusinessPlace,
  //      @EndUserText.label: 'Inv Doc No'
  //      S.InvDocNo,
  //      @EndUserText.label: 'Inv Amount before tax'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.InvAmountBeforeTax,
  //      @EndUserText.label: 'Invoice Amount'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.InvoiceAmount,
  //      @EndUserText.label: 'Invoice Balance Amount'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.InvoiceBalanceAmount,
  //      @EndUserText.label: 'Settled Against Invoices'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.SettledAgainstInvoices,
  //      @EndUserText.label: 'Settled Against CreditNote'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.SettledAgainstCreditNote,
  //      @EndUserText.label: 'Journal Entry Adjusted'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.JournalEntryAdjusted,
  //      @EndUserText.label: 'Payment On Account'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.PaymentOnAccount,
  //      @EndUserText.label: 'Earlier on account amount adjusted against invoice'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.EarlierOnAccountAdjusted,
  //      @EndUserText.label: 'On Account Manual reconciliation'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.OnAccountManualReconciliation,
  //      @EndUserText.label: 'Sales Return'
  //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
  //      S.SalesReturn,
  //      @EndUserText.label: 'Clearing JE'
  //      S.ClearingJE,
  //      @EndUserText.label: 'Last settlement date'
  //      S.LastSettlementDate,
  //      @EndUserText.label: 'Date Taken for settlement'
  //      S.DateTakenForSettlement
  //}
  //where
  //       S.InvDocNo                   is not null
  //  and  S.InvDocNo                   <> ''
  //  and  S.InvoiceBalanceAmount       =  0
  //  and(
  //       S.JournalEntryType           =  'DR'
  //    or S.JournalEntryType           =  'RV'
  //  )
  //  and  B.BillingDocumentIsCancelled <> 'X'
  //
  //  and  S.LineDocument               <> S.BillingDocReferenceDoc


  /////////////////// Records Without Manualreconcile, Sales Return and Cancelled Documents ///////////////////
  as select from    ZC_VKC_Settlement as M

    left outer join ZI_SETTLED_VFY    as V  on  V.CompanyCode        = M.CompanyCode
                                            and V.ClearingFiscalYear = M.ClearingFiscalYear
                                            and V.ClearingDocument   = M.ClearingDocument
                                            and V.LineFiscalYear     = M.LineFiscalYear
                                            and V.LineDocument       = M.LineDocument
                                            and V.LineItem           = M.LineItem

  // header of the invoice (company code + fiscal year + document number + posting date = Inv Date): used to find cancelled documents
    left outer join I_JournalEntry    as H  on  H.CompanyCode        = M.CompanyCode
                                            and H.FiscalYear         = M.LineFiscalYear
                                            and H.AccountingDocument = M.InvDocNo
                                            and H.PostingDate        = M.InvDate

    left outer join zi_stnd_pay_term  as PT on PT.BillingDocument = M.BillingDocReferenceDoc

    left outer join I_BillingDocument as BD on BD.BillingDocument = M.SalesReturnNumber

{
  key M.CompanyCode                   as CompanyCode,
  key M.ClearingFiscalYear            as ClearingFiscalYear,
  key M.ClearingDocument              as ClearingDocument,
  key M.LineFiscalYear                as LineFiscalYear,
  key M.LineDocument                  as LineDocument,
  key M.LineItem                      as LineItem,

      V.IsVerified                    as IsVerified,
      V.IsManualBasic                 as IsManualBasic,
      V.IsManualVerified              as IsManualVerified,

      @EndUserText.label: 'Customer Code'
      M.CustomerCode                  as CustomerCode,
      @EndUserText.label: 'Customer Name'
      M.CustomerName                  as CustomerName,
      @EndUserText.label: 'Customer State'
      M.CustomerState                 as CustomerState,
      @EndUserText.label: 'Receipt Doc No'
      M.ReceiptDocNo                  as ReceiptDocNo,
      @EndUserText.label: 'Manual Reconcilation Number'
      M.ManualReconcilationNumber     as ManualReconcilationNumber,
      @EndUserText.label: 'Sales Return Number'
      M.SalesReturnNumber             as SalesReturnNumber,
      @EndUserText.label: 'Receipt/Settlement Date'
      M.ReceiptSettlementDate         as ReceiptSettlementDate,
      M.CompanyCodeCurrency           as CompanyCodeCurrency,
      @EndUserText.label: 'Receipt Amount'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      M.ReceiptAmount                 as ReceiptAmount,
      @EndUserText.label: 'Billing Doc/Reference Doc'
      M.BillingDocReferenceDoc        as BillingDocReferenceDoc,
      @EndUserText.label: 'Document Date'
      M.InvDate                       as InvDate,

      @EndUserText.label: 'Due Date'
      M.DueDate                       as DueDate,

      @EndUserText.label: 'Journal Entry Type'
      M.JournalEntryType              as JournalEntryType,
      @EndUserText.label: 'Journal Entry Type Name'
      M.JournalEntryTypeName          as JournalEntryTypeName,
      @EndUserText.label: 'Business Place'
      M.BusinessPlace                 as BusinessPlace,
      @EndUserText.label: 'Manual Business Place'
      V.ManualBusinessPlace           as ManualBusinessPlace,
      @EndUserText.label: 'Inv Doc No'
      M.InvDocNo                      as InvDocNo,

      //////////////////////////////////////////////////////////////
      @EndUserText.label: 'Inv Amount before tax'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      M.InvAmountBeforeTax            as InvAmountBeforeTax,

      //      @EndUserText.label: 'Inv Amount before tax'
      //      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'    // 21/11/2026
      //      case
      //        when M.SalesReturnNumber is not initial
      //          then cast( M.InvAmountBeforeTax - BD.TotalNetAmount as abap.curr( 15, 2 ))
      //        else M.InvAmountBeforeTax
      //      end                             as InvAmountBeforeTax,

      /////////////////////////////////////////////////////////////

      @EndUserText.label: 'Invoice Amount'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      M.InvoiceAmount                 as InvoiceAmount,

      /////////////////////////////////////////////////////////////

      @EndUserText.label: 'Invoice Balance Amount'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      case
        when M.SalesReturnNumber is not initial and BD.TotalNetAmount is not null
          then cast( M.InvAmountBeforeTax - BD.TotalNetAmount as abap.curr( 15, 2 ) )
        when ( M.SalesReturn > 0 or M.SettledAgainstCreditNote > 0 )
         and M.InvAmountBeforeTax is not null and M.InvAmountBeforeTax > 0
         and M.InvoiceAmount is not null and M.InvoiceAmount > 0
          then cast(
            cast( M.InvAmountBeforeTax as abap.dec(17,4) )
            - (
              cast( case when M.SalesReturn > 0 then M.SalesReturn else M.SettledAgainstCreditNote end as abap.dec(17,4) )
              * cast( M.InvAmountBeforeTax as abap.dec(17,4) )
              / cast( M.InvoiceAmount as abap.dec(17,4) )
            )
            as abap.curr( 15, 2 )
          )
        else M.InvoiceBalanceAmount
      end                             as InvoiceBalanceAmount,

      /////////////////////////////////////////////////////////////

      @EndUserText.label: 'Settled Against Invoices'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      M.SettledAgainstInvoices        as SettledAgainstInvoices,
      @EndUserText.label: 'Settled Against CreditNote'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      M.SettledAgainstCreditNote      as SettledAgainstCreditNote,
      @EndUserText.label: 'Journal Entry Adjusted'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      M.JournalEntryAdjusted          as JournalEntryAdjusted,
      @EndUserText.label: 'Payment On Account'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      M.PaymentOnAccount              as PaymentOnAccount,
      @EndUserText.label: 'Earlier on account amount adjusted against invoice'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      M.EarlierOnAccountAdjusted      as EarlierOnAccountAdjusted,
      @EndUserText.label: 'On Account Manual reconciliation'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      M.OnAccountManualReconciliation as OnAccountManualReconciliation,


      // @EndUserText.label: 'Sales Return'
      // @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      // M.SalesReturn                   as SalesReturn,

      @EndUserText.label: 'Sales Return'
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      BD.TotalNetAmount               as SalesReturn,

      @EndUserText.label: 'Clearing JE'
      M.ClearingJE                    as ClearingJE,
      @EndUserText.label: 'Last settlement date'
      M.LastSettlementDate            as LastSettlementDate,
      @EndUserText.label: 'Date Taken for settlement'
      M.DateTakenForSettlement        as DateTakenForSettlement,


      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      PT.Inv_Discount                 as Inv_Discount,

      ///////////////// For BAsic Discount Applicable Field 08/12/2026 //////////////
      @EndUserText.label: 'Sales Document'
      PT.SalesDocument                as salesDocument,
      PT.BasicDiscApply               as BasicDiscApply,
      //////////////////////////////////////////////////////////////////////////////

      ///////////////// For Customer Group Field 09/12/2026 //////////////
      PT.CustomerGroupName            as CustomerGroupName
      //////////////////////////////////////////////////////////////////////////////
}
where

  // Invoice document must exist
           M.InvDocNo                    is not null
  and      M.InvDocNo                    <> ''

  // Not manually settled
  //  and(
  //           M.ManualReconcilationNumber   is null
  //    or     M.ManualReconcilationNumber   =  ''
  //  )

  // Two selection scenarios
  and(
           // CASE 1: Sales return exists
           (
             M.SalesReturnNumber         is not null
             and  M.SalesReturnNumber    <> ''

             // Invoice amount must differ from sales return
             and  M.InvoiceAmount        <> M.SalesReturn

             // Remaining balance after sales return
             // and  M.InvoiceBalanceAmount =  M.InvoiceAmount - M.SalesReturn
             and  M.InvoiceBalanceAmount =  0
           )

    or

    // CASE 2: Normal fully settled invoice
    (
      (
           M.SalesReturnNumber           is null
        or M.SalesReturnNumber           =  ''
      )

      and  M.InvoiceBalanceAmount        =  0
    )
  )

  // Exclude reversed documents
  and(
           H.IsReversed                  is null
    or     H.IsReversed                  <> 'X'
  )

  // Exclude reversal documents
  //  and(
  //           H.IsReversal                  is null
  //    or     H.IsReversal                  <> 'X'
  //  )

  // Exclude documents having a reverse document
  and(
           H.ReverseDocument             is null
    or     H.ReverseDocument             =  ''
  )
  and      M.JournalEntryType            =  'RV'
  //  and(
  //           M.InvoiceBalanceAmount        is null
  //    or     M.InvoiceBalanceAmount        =  0
  //  )

  ///////////////// For BAsic Discount Applicable Field 08/12/2026 //////////////
  and(
           PT.BasicDiscApply             is initial
    or     PT.BasicDiscApply             =  ''
    or     PT.BasicDiscApply             =  'Yes'
    or     PT.BasicDiscApply             =  'YES'
  )
//////////////////////////////////////////////////////////////////////////////
