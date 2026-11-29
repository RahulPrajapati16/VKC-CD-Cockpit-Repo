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
           END OF ty_posting_result.

    CLASS-METHODS post_credit_note
      IMPORTING
        iv_company_code  TYPE bukrs
        iv_customer      TYPE kunnr
        iv_inv_doc_no    TYPE char10
        iv_amount        TYPE wrbtr
        iv_currency      TYPE waers
        iv_gl_acc        TYPE saknr DEFAULT '0052400012'
      RETURNING
        VALUE(rs_result) TYPE ty_posting_result.

ENDCLASS.



CLASS ZCL_CD_JE_POSTER IMPLEMENTATION.


  METHOD post_credit_note.
    DATA: lv_today   TYPE dats,
          lt_post    TYPE TABLE FOR ACTION IMPORT i_journalentrytp~Post,
          ls_post    LIKE LINE OF lt_post,
          ls_gl_item LIKE LINE OF ls_post-%param-_GLItems,
          ls_ar_item LIKE LINE OF ls_post-%param-_ARItems.

    lv_today = cl_abap_context_info=>get_system_date( ).
    CLEAR rs_result.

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
    ls_post-%param-AccountingDocumentType       = 'DG'. " Customer Credit Memo
    ls_post-%param-AccountingDocumentHeaderText = |Early Settl Disc { iv_inv_doc_no }|.
    ls_post-%param-DocumentReferenceID          = iv_inv_doc_no.

    " Item 1: GL Debit Line (Rebate Expense)
    ls_gl_item-GLAccount        = iv_gl_acc.
    ls_gl_item-DocumentItemText = |Rebate on Inv { iv_inv_doc_no }|.
    ls_gl_item-_CurrencyAmount  = VALUE #(
      (
        CurrencyRole           = '00'
        Currency               = iv_currency
        JournalEntryItemAmount = iv_amount
      )
    ).
    APPEND ls_gl_item TO ls_post-%param-_GLItems.

    " Item 2: Customer Account Credit Line (AR)
    ls_ar_item-Customer         = lv_kunnr.
    ls_ar_item-DocumentItemText = |CD Credit Memo { iv_inv_doc_no }|.
    ls_ar_item-_CurrencyAmount  = VALUE #(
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
