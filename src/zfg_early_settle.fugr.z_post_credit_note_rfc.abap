FUNCTION z_post_credit_note_rfc.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_COMPANY_CODE) TYPE  BUKRS
*"     VALUE(IV_CUSTOMER) TYPE  KUNNR
*"     VALUE(IV_AMOUNT) TYPE  WRBTR
*"     VALUE(IV_CURRENCY) TYPE  WAERS
*"     VALUE(IV_INV_DOC_NO) TYPE  CHAR10
*"     VALUE(IV_GL_ACC) TYPE  SAKNR OPTIONAL
*"  EXPORTING
*"     VALUE(EV_BELNR) TYPE  BELNR_D
*"     VALUE(EV_GJAHR) TYPE  GJAHR
*"     VALUE(EV_SUCCESS) TYPE  ABAP_BOOLEAN
*"     VALUE(EV_MESSAGE) TYPE  BAPI_MSG
*"----------------------------------------------------------------------
  CLEAR: ev_belnr, ev_gjahr, ev_success, ev_message.

  DATA(ls_result) = zcl_cd_je_poster=>post_credit_note(
    iv_company_code = iv_company_code
    iv_customer     = iv_customer
    iv_inv_doc_no   = iv_inv_doc_no
    iv_amount       = iv_amount
    iv_currency     = iv_currency
    iv_gl_acc       = iv_gl_acc ).

  ev_success = ls_result-success.
  ev_belnr   = ls_result-accounting_doc.
  ev_gjahr   = ls_result-fiscal_year.
  ev_message = ls_result-message.

ENDFUNCTION.
