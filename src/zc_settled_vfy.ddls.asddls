@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Verified Settled Invoices - Projection'
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZC_SETTLED_VFY
  provider contract transactional_query
  as projection on ZI_SETTLED_VFY
{
  key CompanyCode,
  key ClearingFiscalYear,
  key ClearingDocument,
  key LineFiscalYear,
  key LineDocument,
  key LineItem,


      CustomerCode,
      CustomerName,
      CustomerState,
      ReceiptDocNo,
      ManualReconcilationNumber,
      SalesReturnNumber,
      ReceiptSettlementDate,
      CompanyCodeCurrency,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      ReceiptAmount,
      BillingDocReferenceDoc,
      InvDate,
      DueDate,
      ManualDueDays,
      ManualDueDate,
      ManualDaysDiff,
      ManualDiscountPercent,
      ManualDiscountAmount,
      JournalEntryType,
      JournalEntryTypeName,
      BusinessPlace,
      ManualBusinessPlace,
      InvDocNo,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      InvAmountBeforeTax,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      InvoiceAmount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      InvoiceBalanceAmount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      SettledAgainstInvoices,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      SettledAgainstCreditNote,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      JournalEntryAdjusted,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      PaymentOnAccount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      EarlierOnAccountAdjusted,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      OnAccountManualReconciliation,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      SalesReturn,
      ClearingJE,
      LastSettlementDate,
      DateTakenForSettlement,
      LocalLastChanged,
      VerifiedAt,
      VerifiedBy,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      BasicDiscount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      UpdatedBasicDiscount,
      IsVerified,
      IsManualBasic,
      IsManualVerified,
      ClusterGrp,
      ManualCluster,
      IsClusterChanged,
      IsClusterVerified,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      AddDiscount,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      ManualAddDiscount,
      IsManualAdd,
      IsAddVerified,
      CdDocNo,
      CdFiscalYear,
      CdPostingDate,
      CdStatus,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      disc_app_amt,
      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'
      inv_discount,
      TotalDiscount
}
