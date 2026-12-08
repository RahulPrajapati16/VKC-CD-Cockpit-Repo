CLASS zcl_cd_je_poster DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES: BEGIN OF ty_posting_result,
             success        TYPE abap_boolean,
             accounting_doc TYPE belnr_d,
             fiscal_year    TYPE gjahr,
             message        TYPE string,
           END OF ty_posting_result,

           BEGIN OF ty_posting_defaults,
             doc_type         TYPE d_journalentrypostparameter-accountingdocumenttype,
             gl_account       TYPE d_journalentrypostglitemp-glaccount,
             round_gl_account TYPE d_journalentrypostglitemp-glaccount,
             business_place   TYPE d_journalentrypostglitemp-businessplace,
             cost_center      TYPE d_journalentrypostglitemp-costcenter,
             profit_center    TYPE d_journalentrypostglitemp-profitcenter,
           END OF ty_posting_defaults.

    CLASS-METHODS resolve_posting_defaults
      IMPORTING
        iv_company_code   TYPE bukrs
        iv_inv_doc_no     TYPE char10
        iv_fiscal_year    TYPE zi_settled_vfy-linefiscalyear OPTIONAL
        iv_billing_doc    TYPE char20 OPTIONAL
        iv_business_place TYPE d_journalentrypostglitemp-businessplace OPTIONAL
        iv_cluster_code   TYPE zi_settled_vfy-clustergrp OPTIONAL
        iv_gl_acc         TYPE saknr OPTIONAL
      EXPORTING
        es_defaults       TYPE ty_posting_defaults
        ev_error          TYPE string.

    CLASS-METHODS post_credit_note
      IMPORTING
        iv_company_code   TYPE bukrs
        iv_customer       TYPE kunnr
        iv_inv_doc_no     TYPE char10
        iv_amount         TYPE wrbtr
        iv_currency       TYPE waers
        iv_gl_acc         TYPE saknr OPTIONAL
        iv_fiscal_year    TYPE zi_settled_vfy-linefiscalyear OPTIONAL
        iv_billing_doc    TYPE char20 OPTIONAL
        iv_business_place TYPE d_journalentrypostglitemp-businessplace OPTIONAL
        iv_cost_center    TYPE d_journalentrypostglitemp-costcenter OPTIONAL
        iv_profit_center  TYPE d_journalentrypostglitemp-profitcenter OPTIONAL
      RETURNING
        VALUE(rs_result)  TYPE ty_posting_result.

  PRIVATE SECTION.
    CLASS-METHODS resolve_doc_type
      RETURNING
        VALUE(rv_doc_type) TYPE d_journalentrypostparameter-accountingdocumenttype.

    CLASS-METHODS resolve_gl_account
      IMPORTING
        iv_company_code TYPE bukrs
        iv_doc_type     TYPE d_journalentrypostparameter-accountingdocumenttype
        iv_gl_acc       TYPE saknr OPTIONAL
      EXPORTING
        ev_gl_account   TYPE d_journalentrypostglitemp-glaccount
        ev_error        TYPE string.

    CLASS-METHODS resolve_org_assignments
      IMPORTING
        iv_company_code   TYPE bukrs
        iv_inv_doc_no     TYPE char10
        iv_fiscal_year    TYPE zi_settled_vfy-linefiscalyear OPTIONAL
        iv_billing_doc    TYPE char20 OPTIONAL
        iv_business_place TYPE d_journalentrypostglitemp-businessplace OPTIONAL
        iv_cluster_code   TYPE zi_settled_vfy-clustergrp OPTIONAL
      EXPORTING
        ev_business_place TYPE d_journalentrypostglitemp-businessplace
        ev_cost_center    TYPE d_journalentrypostglitemp-costcenter
        ev_profit_center  TYPE d_journalentrypostglitemp-profitcenter
        ev_error          TYPE string.

ENDCLASS.



CLASS ZCL_CD_JE_POSTER IMPLEMENTATION.


  METHOD resolve_doc_type.
    TYPES: BEGIN OF ty_doc_type_txt,
             doctype TYPE d_journalentrypostparameter-accountingdocumenttype,
             name    TYPE string,
           END OF ty_doc_type_txt.

    DATA lt_doc_types TYPE STANDARD TABLE OF ty_doc_type_txt WITH EMPTY KEY.

    SELECT SINGLE AccountingDocumentType
      FROM I_AccountingDocumentType
      WHERE AccountingDocumentType   = 'TD'
        AND CustomerPostingIsAllowed = 'X'
      INTO @rv_doc_type.

    IF rv_doc_type IS INITIAL.
      rv_doc_type = 'TD'.
    ENDIF.

    IF rv_doc_type IS INITIAL.
      SELECT t~AccountingDocumentType,
             txt~AccountingDocumentTypeName
        FROM I_AccountingDocumentType AS t
        INNER JOIN I_AccountingDocumentTypeText AS txt
          ON txt~AccountingDocumentType = t~AccountingDocumentType
        WHERE t~CustomerPostingIsAllowed = 'X'
          AND txt~Language                = 'E'
        INTO TABLE @lt_doc_types.

      LOOP AT lt_doc_types INTO DATA(ls_dt).
        DATA(lv_name) = to_upper( ls_dt-name ).
        IF ( lv_name CS 'CREDIT MEMO' OR lv_name CS 'CREDIT NOTE' )
           AND NOT ( lv_name CS 'VENDOR' OR lv_name CS 'SUPPLIER' ).
          rv_doc_type = ls_dt-doctype.
          EXIT.
        ENDIF.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD resolve_gl_account.
    TYPES: BEGIN OF ty_gl_cand,
             glaccount     TYPE d_journalentrypostglitemp-glaccount,
             glaccounttype TYPE c LENGTH 1,
             name          TYPE string,
             longname      TYPE string,
           END OF ty_gl_cand.

    DATA: lt_cands TYPE STANDARD TABLE OF ty_gl_cand WITH EMPTY KEY,
          lv_gl_in TYPE d_journalentrypostglitemp-glaccount.

    CLEAR: ev_gl_account, ev_error.

    " 1. If caller explicitly passed a G/L account, validate it in Company Code G/L master
    IF iv_gl_acc IS NOT INITIAL.
      lv_gl_in = iv_gl_acc.
      IF lv_gl_in CO '0123456789 '.
        lv_gl_in = |{ lv_gl_in ALPHA = IN }|.
      ENDIF.

      SELECT SINGLE GLAccount
        FROM I_GLAccountInCompanyCode
        WHERE CompanyCode                = @iv_company_code
          AND GLAccount                  = @lv_gl_in
          AND AccountIsBlockedForPosting = ''
          AND AccountIsMarkedForDeletion = ''
        INTO @ev_gl_account.

      IF ev_gl_account IS INITIAL.
        ev_error = |G/L Account { lv_gl_in } is not active for Company Code { iv_company_code }.|.
      ENDIF.
      RETURN.
    ENDIF.

    " 2. Check existing active Early Settlement / CD Rebate postings in Journal Entry history
    IF iv_doc_type IS NOT INITIAL.
      SELECT SINGLE itm~GLAccount
        FROM I_OperationalAcctgDocItem AS itm
        INNER JOIN I_JournalEntry AS hdr
          ON  hdr~CompanyCode        = itm~CompanyCode
          AND hdr~FiscalYear         = itm~FiscalYear
          AND hdr~AccountingDocument = itm~AccountingDocument
        INNER JOIN I_GLAccountInCompanyCode AS cc
          ON  cc~CompanyCode = itm~CompanyCode
          AND cc~GLAccount   = itm~GLAccount
        INNER JOIN I_CompanyCode AS comp
          ON  comp~CompanyCode = itm~CompanyCode
        INNER JOIN I_GLAccountInChartOfAccounts AS coa
          ON  coa~ChartOfAccounts = comp~ChartOfAccounts
          AND coa~GLAccount       = itm~GLAccount
        WHERE itm~CompanyCode                = @iv_company_code
          AND itm~FinancialAccountType       = 'S'
          AND itm~DebitCreditCode            = 'S'
          AND hdr~AccountingDocumentType     = @iv_doc_type
          AND hdr~IsReversed                 = ''
          AND hdr~IsReversal                 = ''
          AND ( hdr~AccountingDocumentHeaderText LIKE 'Early Settl Disc%'
             OR itm~DocumentItemText             LIKE 'CD Rebate%'
             OR itm~DocumentItemText             LIKE 'Rebate on Inv%' )
          AND cc~AccountIsBlockedForPosting  = ''
          AND cc~AccountIsMarkedForDeletion  = ''
          AND cc~ReconciliationAccountType   = ''
          AND coa~IsProfitLossAccount        = 'X'
        INTO @ev_gl_account.
      IF ev_gl_account IS NOT INITIAL.
        RETURN.
      ENDIF.
    ENDIF.

    " 3. Resolve from G/L Account Master (Chart of Accounts + Company Code + G/L Texts)
    SELECT cc~GLAccount,
           coa~GLAccountType,
           txt~GLAccountName,
           txt~GLAccountLongName
      FROM I_GLAccountInCompanyCode AS cc
      INNER JOIN I_CompanyCode AS comp
        ON comp~CompanyCode = cc~CompanyCode
      INNER JOIN I_GLAccountInChartOfAccounts AS coa
        ON  coa~ChartOfAccounts = comp~ChartOfAccounts
        AND coa~GLAccount       = cc~GLAccount
      INNER JOIN I_GlAccountTextInCompanycode AS txt
        ON  txt~CompanyCode = cc~CompanyCode
        AND txt~GLAccount   = cc~GLAccount
      WHERE cc~CompanyCode                = @iv_company_code
        AND cc~AccountIsBlockedForPosting = ''
        AND cc~AccountIsMarkedForDeletion = ''
        AND cc~ReconciliationAccountType  = ''
        AND coa~IsProfitLossAccount       = 'X'
        AND txt~Language                  = 'E'
      INTO TABLE @lt_cands.

    DATA: lv_best_score TYPE i VALUE 999,
          lv_score      TYPE i,
          lv_text       TYPE string.

    LOOP AT lt_cands INTO DATA(ls_cand).
      lv_text = to_upper( |{ ls_cand-longname } { ls_cand-name }| ).
      IF lv_text CS 'RECEIVED' OR lv_text CS 'PURCHASE' OR lv_text CS 'VENDOR' OR lv_text CS 'SUPPLIER'.
        CONTINUE.
      ENDIF.

      lv_score = 999.
      IF lv_text CS 'EARLY SETTL' OR lv_text CS 'CD REBATE'.
        lv_score = 10.
      ELSEIF lv_text CS 'CASH DISC'.
        lv_score = 20.
      ELSEIF lv_text CS 'REBATE'.
        lv_score = 30.
      ELSEIF lv_text CS 'DISC' AND ( lv_text CS 'ALLOW' OR lv_text CS 'SALES' OR lv_text CS 'SETTL' ).
        lv_score = 40.
      ENDIF.

      IF lv_score < 999.
        IF ls_cand-glaccounttype <> 'P'.
          lv_score = lv_score + 100.
        ENDIF.
        IF lv_score < lv_best_score.
          lv_best_score = lv_score.
          ev_gl_account = ls_cand-glaccount.
        ENDIF.
      ENDIF.
    ENDLOOP.

    IF ev_gl_account IS INITIAL.
      ev_error = |No active Cash Discount / Rebate G/L Account found in master for Company Code { iv_company_code }.|.
    ENDIF.
  ENDMETHOD.


  METHOD resolve_org_assignments.
    TYPES: BEGIN OF ty_cluster_cc,
             costcenter TYPE zi_cost_cluster-costcenter,
           END OF ty_cluster_cc,
           BEGIN OF ty_cc_prctr,
             costcenter   TYPE d_journalentrypostglitemp-costcenter,
             profitcenter TYPE d_journalentrypostglitemp-profitcenter,
           END OF ty_cc_prctr.

    DATA: lv_today          TYPE dats,
          lv_gjahr          TYPE gjahr,
          lv_bill_doc       TYPE i_billingdocumentitem-billingdocument,
          lv_cluster_code   TYPE zi_settled_vfy-clustergrp,
          lt_clusters       TYPE STANDARD TABLE OF ty_cluster_cc WITH EMPTY KEY,
          lt_cc_prctr       TYPE STANDARD TABLE OF ty_cc_prctr WITH EMPTY KEY,
          lv_fallback_prctr TYPE d_journalentrypostglitemp-profitcenter.

    CLEAR: ev_business_place, ev_cost_center, ev_profit_center, ev_error.
    lv_today = cl_abap_context_info=>get_system_date( ).
    IF iv_fiscal_year IS NOT INITIAL.
      lv_gjahr = iv_fiscal_year.
    ENDIF.

    ev_business_place = iv_business_place.

    " Format billing document reference if numeric
    IF iv_billing_doc IS NOT INITIAL.
      lv_bill_doc = iv_billing_doc.
      IF lv_bill_doc CO '0123456789 '.
        lv_bill_doc = |{ lv_bill_doc ALPHA = IN }|.
      ENDIF.
    ENDIF.

    " 1. Resolve BusinessPlace, CostCenter, ProfitCenter from Original Invoice Accounting Doc
    IF iv_inv_doc_no IS NOT INITIAL.
      IF ev_business_place IS INITIAL.
        IF lv_gjahr IS NOT INITIAL.
          SELECT SINGLE BusinessPlace
            FROM I_OperationalAcctgDocItem
            WHERE CompanyCode        = @iv_company_code
              AND FiscalYear         = @lv_gjahr
              AND AccountingDocument = @iv_inv_doc_no
              AND BusinessPlace      IS NOT INITIAL
            INTO @ev_business_place.
        ELSE.
          SELECT SINGLE BusinessPlace
            FROM I_OperationalAcctgDocItem
            WHERE CompanyCode        = @iv_company_code
              AND AccountingDocument = @iv_inv_doc_no
              AND BusinessPlace      IS NOT INITIAL
            INTO @ev_business_place.
        ENDIF.
      ENDIF.

      IF lv_gjahr IS NOT INITIAL.
        SELECT SINGLE CostCenter
          FROM I_OperationalAcctgDocItem
          WHERE CompanyCode        = @iv_company_code
            AND FiscalYear         = @lv_gjahr
            AND AccountingDocument = @iv_inv_doc_no
            AND CostCenter         IS NOT INITIAL
          INTO @ev_cost_center.

        SELECT SINGLE ProfitCenter
          FROM I_OperationalAcctgDocItem
          WHERE CompanyCode        = @iv_company_code
            AND FiscalYear         = @lv_gjahr
            AND AccountingDocument = @iv_inv_doc_no
            AND ProfitCenter       IS NOT INITIAL
          INTO @ev_profit_center.
      ELSE.
        SELECT SINGLE CostCenter
          FROM I_OperationalAcctgDocItem
          WHERE CompanyCode        = @iv_company_code
            AND AccountingDocument = @iv_inv_doc_no
            AND CostCenter         IS NOT INITIAL
          INTO @ev_cost_center.

        SELECT SINGLE ProfitCenter
          FROM I_OperationalAcctgDocItem
          WHERE CompanyCode        = @iv_company_code
            AND AccountingDocument = @iv_inv_doc_no
            AND ProfitCenter       IS NOT INITIAL
          INTO @ev_profit_center.
      ENDIF.
    ENDIF.

    " 2. Fallback to Billing Document Item master/transactional data for ProfitCenter / CostCenter
    IF ( ev_profit_center IS INITIAL OR ev_cost_center IS INITIAL ) AND lv_bill_doc IS NOT INITIAL.
      IF ev_business_place IS INITIAL.
        SELECT SINGLE BusinessPlace
          FROM I_OperationalAcctgDocItem
          WHERE CompanyCode     = @iv_company_code
            AND BillingDocument = @lv_bill_doc
            AND BusinessPlace   IS NOT INITIAL
          INTO @ev_business_place.
      ENDIF.

      IF ev_profit_center IS INITIAL.
        SELECT SINGLE ProfitCenter
          FROM I_BillingDocumentItem
          WHERE BillingDocument = @lv_bill_doc
            AND ProfitCenter    IS NOT INITIAL
          INTO @ev_profit_center.
      ENDIF.

      IF ev_cost_center IS INITIAL.
        SELECT SINGLE CostCenter
          FROM I_BillingDocumentItem
          WHERE BillingDocument = @lv_bill_doc
            AND CostCenter      IS NOT INITIAL
          INTO @ev_cost_center.
      ENDIF.
    ENDIF.

    " 3. Resolve CostCenter from Cluster master (ZI_COST_CLUSTER) validated against I_CostCenter
    IF ev_cost_center IS INITIAL AND iv_cluster_code IS NOT INITIAL.
      lv_cluster_code = iv_cluster_code.
      SELECT CostCenter
        FROM zi_cost_cluster
        WHERE ClusterCode = @lv_cluster_code
          AND IsActive    = 'X'
          AND ( FromDate IS INITIAL OR FromDate <= @lv_today )
          AND ( ToDate   IS INITIAL OR ToDate   >= @lv_today )
        INTO TABLE @lt_clusters.

      IF lt_clusters IS NOT INITIAL.
        IF ev_profit_center IS NOT INITIAL.
          SELECT CostCenter, ProfitCenter
            FROM I_CostCenter
            FOR ALL ENTRIES IN @lt_clusters
            WHERE CompanyCode                  = @iv_company_code
              AND CostCenter                   = @lt_clusters-costcenter
              AND ProfitCenter                 = @ev_profit_center
              AND ValidityStartDate            <= @lv_today
              AND ValidityEndDate              >= @lv_today
              AND IsBlkdForPrimaryCostsPosting = ''
            INTO TABLE @lt_cc_prctr.
          READ TABLE lt_cc_prctr INTO DATA(ls_cc_match) INDEX 1.
          IF sy-subrc = 0.
            ev_cost_center = ls_cc_match-costcenter.
          ENDIF.
        ENDIF.

        IF ev_cost_center IS INITIAL.
          SELECT CostCenter, ProfitCenter
            FROM I_CostCenter
            FOR ALL ENTRIES IN @lt_clusters
            WHERE CompanyCode                  = @iv_company_code
              AND CostCenter                   = @lt_clusters-costcenter
              AND ValidityStartDate            <= @lv_today
              AND ValidityEndDate              >= @lv_today
              AND IsBlkdForPrimaryCostsPosting = ''
            INTO TABLE @lt_cc_prctr.
          READ TABLE lt_cc_prctr INTO ls_cc_match INDEX 1.
          IF sy-subrc = 0.
            ev_cost_center = ls_cc_match-costcenter.
            IF ev_profit_center IS INITIAL AND ls_cc_match-profitcenter IS NOT INITIAL.
              ev_profit_center = ls_cc_match-profitcenter.
            ENDIF.
          ENDIF.
        ENDIF.
      ENDIF.
    ENDIF.

    " 4. Fallback CostCenter from standard Cost Center master (I_CostCenter) matching ProfitCenter
    IF ev_cost_center IS INITIAL AND ev_profit_center IS NOT INITIAL.
      SELECT SINGLE CostCenter
        FROM I_CostCenter
        WHERE CompanyCode                  = @iv_company_code
          AND ProfitCenter                 = @ev_profit_center
          AND ValidityStartDate            <= @lv_today
          AND ValidityEndDate              >= @lv_today
          AND IsBlkdForPrimaryCostsPosting = ''
        INTO @ev_cost_center.
    ENDIF.

    " 5. Last fallback: active CostCenter with ProfitCenter in CompanyCode
    IF ev_cost_center IS INITIAL.
      SELECT SINGLE CostCenter, ProfitCenter
        FROM I_CostCenter
        WHERE CompanyCode                  = @iv_company_code
          AND ProfitCenter                 IS NOT INITIAL
          AND ValidityStartDate            <= @lv_today
          AND ValidityEndDate              >= @lv_today
          AND IsBlkdForPrimaryCostsPosting = ''
        INTO (@ev_cost_center, @lv_fallback_prctr).
      IF ev_profit_center IS INITIAL AND lv_fallback_prctr IS NOT INITIAL.
        ev_profit_center = lv_fallback_prctr.
      ENDIF.
    ENDIF.

    " 6. Ensure ProfitCenter is populated from CostCenter master if still empty
    IF ev_cost_center IS NOT INITIAL AND ev_profit_center IS INITIAL.
      SELECT SINGLE ProfitCenter
        FROM I_CostCenter
        WHERE CompanyCode       = @iv_company_code
          AND CostCenter        = @ev_cost_center
          AND ValidityStartDate <= @lv_today
          AND ValidityEndDate   >= @lv_today
          AND ProfitCenter      IS NOT INITIAL
        INTO @ev_profit_center.
    ENDIF.

    IF ev_cost_center IS INITIAL.
      ev_error = |No active Cost Center found in master for Company Code { iv_company_code } (Invoice { iv_inv_doc_no }).|.
    ELSEIF ev_profit_center IS INITIAL.
      ev_error = |No Profit Center found in master for Company Code { iv_company_code } / Cost Center { ev_cost_center }.|.
    ENDIF.
  ENDMETHOD.


  METHOD resolve_posting_defaults.
    CLEAR: es_defaults, ev_error.

    es_defaults-doc_type = resolve_doc_type( ).
    IF es_defaults-doc_type IS INITIAL.
      ev_error = |No Customer Credit Memo document type found in master configuration.|.
      RETURN.
    ENDIF.

    resolve_gl_account(
      EXPORTING
        iv_company_code = iv_company_code
        iv_doc_type     = es_defaults-doc_type
        iv_gl_acc       = iv_gl_acc
      IMPORTING
        ev_gl_account   = es_defaults-gl_account
        ev_error        = ev_error ).
    IF ev_error IS NOT INITIAL.
      RETURN.
    ENDIF.

    resolve_org_assignments(
      EXPORTING
        iv_company_code   = iv_company_code
        iv_inv_doc_no     = iv_inv_doc_no
        iv_fiscal_year    = iv_fiscal_year
        iv_billing_doc    = iv_billing_doc
        iv_business_place = iv_business_place
        iv_cluster_code   = iv_cluster_code
      IMPORTING
        ev_business_place = es_defaults-business_place
        ev_cost_center    = es_defaults-cost_center
        ev_profit_center  = es_defaults-profit_center
        ev_error          = ev_error ).

    " Resolve Round Off G/L Account from Company Code G/L master
    SELECT SINGLE cc~GLAccount
      FROM I_GLAccountInCompanyCode AS cc
      INNER JOIN I_CompanyCode AS comp
        ON comp~CompanyCode = cc~CompanyCode
      INNER JOIN I_GLAccountInChartOfAccounts AS coa
        ON  coa~ChartOfAccounts = comp~ChartOfAccounts
        AND coa~GLAccount       = cc~GLAccount
      INNER JOIN I_GLAccountText AS txt
        ON  txt~ChartOfAccounts = comp~ChartOfAccounts
        AND txt~GLAccount       = cc~GLAccount
        AND txt~Language        = 'E'
      WHERE cc~CompanyCode                = @iv_company_code
        AND cc~AccountIsBlockedForPosting = ''
        AND cc~AccountIsMarkedForDeletion = ''
        AND cc~ReconciliationAccountType  = ''
        AND coa~IsProfitLossAccount       = 'X'
        AND ( upper( txt~GLAccountName )     LIKE '%ROUND%'
           OR upper( txt~GLAccountLongName ) LIKE '%ROUND%' )
      INTO @es_defaults-round_gl_account.
  ENDMETHOD.


  METHOD post_credit_note.
    DATA: lv_today    TYPE dats,
          ls_defaults TYPE ty_posting_defaults,
          lv_error    TYPE string,
          lt_post     TYPE TABLE FOR ACTION IMPORT i_journalentrytp~Post,
          ls_post     LIKE LINE OF lt_post,
          ls_gl_item  LIKE LINE OF ls_post-%param-_GLItems,
          ls_ar_item  LIKE LINE OF ls_post-%param-_ARItems.

    lv_today = cl_abap_context_info=>get_system_date( ).
    CLEAR rs_result.

    resolve_posting_defaults(
      EXPORTING
        iv_company_code   = iv_company_code
        iv_inv_doc_no     = iv_inv_doc_no
        iv_fiscal_year    = iv_fiscal_year
        iv_billing_doc    = iv_billing_doc
        iv_business_place = iv_business_place
        iv_gl_acc         = iv_gl_acc
      IMPORTING
        es_defaults       = ls_defaults
        ev_error          = lv_error ).

    IF iv_cost_center IS NOT INITIAL.
      ls_defaults-cost_center = iv_cost_center.
    ENDIF.
    IF iv_profit_center IS NOT INITIAL.
      ls_defaults-profit_center = iv_profit_center.
    ENDIF.

    IF lv_error IS NOT INITIAL.
      rs_result-success = abap_false.
      rs_result-message = lv_error.
      RETURN.
    ENDIF.

    " 1. Format Customer Code (ensure leading zeros if numeric)
    DATA(lv_kunnr) = iv_customer.
    IF lv_kunnr CO '0123456789 '.
      lv_kunnr = |{ lv_kunnr ALPHA = IN }|.
    ENDIF.

    " 2. Build Post Parameter Header
    ls_post-%cid                                = |CID_{ iv_inv_doc_no }|.
    ls_post-%param-CompanyCode                  = iv_company_code.
    ls_post-%param-DocumentDate                 = lv_today.
    ls_post-%param-PostingDate                  = lv_today.
    ls_post-%param-AccountingDocumentType       = ls_defaults-doc_type.
    ls_post-%param-BusinessTransactionType      = 'RFBU'.
    ls_post-%param-AccountingDocumentHeaderText = |Early Settl Disc { iv_inv_doc_no }|.
    ls_post-%param-DocumentReferenceID          = iv_inv_doc_no.

    " Item 1: GL Debit Line (Rebate Expense)
    ls_gl_item-GLAccountLineItem = '000001'.
    ls_gl_item-GLAccount         = ls_defaults-gl_account.
    ls_gl_item-CostCenter        = ls_defaults-cost_center.
    ls_gl_item-ProfitCenter      = ls_defaults-profit_center.
    ls_gl_item-BusinessPlace     = ls_defaults-business_place.
    ls_gl_item-DocumentItemText  = |Rebate on Inv { iv_inv_doc_no }|.
    ls_gl_item-_CurrencyAmount   = VALUE #(
      (
        CurrencyRole           = '00'
        Currency               = iv_currency
        JournalEntryItemAmount = iv_amount
      )
    ).
    APPEND ls_gl_item TO ls_post-%param-_GLItems.

    " Item 2: Customer Account Credit Line (AR)
    ls_ar_item-GLAccountLineItem = '000002'.
    ls_ar_item-Customer          = lv_kunnr.
    ls_ar_item-BusinessPlace     = ls_defaults-business_place.
    ls_ar_item-DocumentItemText  = |CD Credit Memo { iv_inv_doc_no }|.
    ls_ar_item-_CurrencyAmount   = VALUE #(
      (
        CurrencyRole           = '00'
        Currency               = iv_currency
        JournalEntryItemAmount = iv_amount * -1
      )
    ).
    APPEND ls_ar_item TO ls_post-%param-_ARItems.

    APPEND ls_post TO lt_post.

    " 3. Execute Post Action on I_JournalEntryTP
    MODIFY ENTITIES OF i_journalentrytp PRIVILEGED
      ENTITY JournalEntry
      EXECUTE Post
      FROM lt_post
      FAILED   DATA(ls_failed)
      REPORTED DATA(ls_reported)
      MAPPED   DATA(ls_mapped).

    IF ls_failed IS INITIAL.
      " Commit this LUW to trigger the finalize/adjustnumbers sequence of I_JournalEntryTP
      COMMIT ENTITIES
        RESPONSE OF i_journalentrytp
        FAILED   DATA(ls_commit_failed)
        REPORTED DATA(ls_commit_reported).

      IF ls_commit_failed IS INITIAL.
        rs_result-success = abap_true.
        READ TABLE ls_mapped-journalentry INTO DATA(ls_je) INDEX 1.
        IF sy-subrc = 0.
          rs_result-accounting_doc = ls_je-AccountingDocument.
          rs_result-fiscal_year    = ls_je-FiscalYear.
        ENDIF.

        IF rs_result-accounting_doc IS INITIAL.
          rs_result-accounting_doc = 'POSTED'.
          rs_result-fiscal_year    = lv_today(4).
        ENDIF.

        rs_result-message = |Credit Note { rs_result-accounting_doc } created successfully.|.
      ELSE.
        rs_result-success = abap_false.
        rs_result-message = |Commit failed during Credit Note generation.|.
      ENDIF.

    ELSE.
      rs_result-success = abap_false.
      LOOP AT ls_reported-journalentry INTO DATA(ls_rep) WHERE %msg IS NOT INITIAL.
        rs_result-message = ls_rep-%msg->if_message~get_text( ).
        EXIT.
      ENDLOOP.
      IF rs_result-message IS INITIAL.
        rs_result-message = |Failed to post Credit Note for Invoice { iv_inv_doc_no }.|.
      ENDIF.
    ENDIF.

  ENDMETHOD.
ENDCLASS.
