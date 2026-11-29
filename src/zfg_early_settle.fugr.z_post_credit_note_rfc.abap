FUNCTION z_post_credit_note_rfc.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_COMPANY_CODE) TYPE  BUKRS
*"     VALUE(IV_CUSTOMER) TYPE  KUNNR
*"     VALUE(IV_AMOUNT) TYPE  WRBTR
*"     VALUE(IV_CURRENCY) TYPE  WAERS
*"     VALUE(IV_INV_DOC_NO) TYPE  CHAR10
*"     VALUE(IV_GL_ACC) TYPE  SAKNR DEFAULT '0052400012'
*"  EXPORTING
*"     VALUE(EV_BELNR) TYPE  BELNR_D
*"     VALUE(EV_GJAHR) TYPE  GJAHR
*"     VALUE(EV_SUCCESS) TYPE  ABAP_BOOLEAN
*"     VALUE(EV_MESSAGE) TYPE  BAPI_MSG
*"----------------------------------------------------------------------
  DATA: lv_today   TYPE dats,
        lt_post    TYPE TABLE FOR ACTION IMPORT i_journalentrytp~Post,
        ls_post    LIKE LINE OF lt_post,
        ls_gl_item LIKE LINE OF ls_post-%param-_GLItems,
        ls_ar_item LIKE LINE OF ls_post-%param-_ARItems.

  CLEAR: ev_belnr, ev_gjahr, ev_success, ev_message.
  lv_today = cl_abap_context_info=>get_system_date( ).

  " 1. Format Customer Code
  DATA(lv_kunnr) = iv_customer.
  IF lv_kunnr CO '0123456789 '.
    lv_kunnr = |{ lv_kunnr ALPHA = IN }|.
  ENDIF.

  " 2. Build Deep Parameter for Post
  ls_post-%cid                                = |CID_{ iv_inv_doc_no }|.
  ls_post-%param-CompanyCode                  = iv_company_code.
  ls_post-%param-DocumentDate                 = lv_today.
  ls_post-%param-PostingDate                  = lv_today.
  ls_post-%param-AccountingDocumentType       = 'DG'. " Credit Memo
  ls_post-%param-AccountingDocumentHeaderText = |Early Settl Disc { iv_inv_doc_no }|.
  ls_post-%param-DocumentReferenceID          = iv_inv_doc_no.

  " GL Item (Debit)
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

  " AR Item (Credit)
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

  " 3. Call I_JournalEntryTP
  MODIFY ENTITIES OF i_journalentrytp PRIVILEGED
    ENTITY JournalEntry
    EXECUTE Post
    FROM lt_post
    FAILED   DATA(ls_failed)
    REPORTED DATA(ls_reported)
    MAPPED   DATA(ls_mapped).

  IF ls_failed IS INITIAL.
    " Inside an independent RFC session, COMMIT ENTITIES is 100% legal!
    COMMIT ENTITIES
      RESPONSE OF i_journalentrytp
      FAILED   DATA(ls_commit_failed)
      REPORTED DATA(ls_commit_reported).

    IF ls_commit_failed IS INITIAL AND ls_mapped-journalentry IS NOT INITIAL.
      ev_success = abap_true.
      ev_belnr   = ls_mapped-journalentry[ 1 ]-AccountingDocument.
      ev_gjahr   = ls_mapped-journalentry[ 1 ]-FiscalYear.

      IF ev_belnr IS INITIAL.
        ev_belnr = 'POSTED'.
        ev_gjahr = lv_today(4).
      ENDIF.

      ev_message = |Credit Note { ev_belnr } created successfully.|.
    ELSE.
      ev_success = abap_false.
      ev_message = |Commit failed during Credit Note posting.|.
    ENDIF.
  ELSE.
    ev_success = abap_false.
    LOOP AT ls_reported-journalentry INTO DATA(ls_rep) WHERE %msg IS NOT INITIAL.
      ev_message = ls_rep-%msg->if_message~get_text( ).
      EXIT.
    ENDLOOP.
    IF ev_message IS INITIAL.
      ev_message = |Failed to post Credit Note for Invoice { iv_inv_doc_no }.|.
    ENDIF.
  ENDIF.

ENDFUNCTION.
