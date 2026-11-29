CLASS lhc_settledvfy DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_pending_je,
             tky      TYPE STRUCTURE FOR KEY OF zi_settled_vfy,
             cid      TYPE abp_behv_cid,
             comp     TYPE bukrs,
             customer TYPE kunnr,
             inv_doc  TYPE char10,
             currency TYPE waers,
             amount   TYPE decfloat34,
           END OF ty_pending_je,

           BEGIN OF ty_posted_je,
             tky    TYPE STRUCTURE FOR KEY OF zi_settled_vfy,
             je_pid TYPE abp_behv_pid,
           END OF ty_posted_je.

    CLASS-DATA: mt_pending_je TYPE STANDARD TABLE OF ty_pending_je WITH EMPTY KEY,
                mt_posted_je  TYPE STANDARD TABLE OF ty_posted_je  WITH EMPTY KEY.

  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      REQUEST requested_authorizations FOR settledvfy RESULT result.

    METHODS postcreditnote FOR MODIFY
      IMPORTING keys FOR ACTION settledvfy~postcreditnote RESULT result.

    METHODS postjournalentry FOR DETERMINE ON SAVE
      IMPORTING keys FOR settledvfy~postjournalentry.
ENDCLASS.


CLASS lhc_settledvfy IMPLEMENTATION.

  METHOD get_global_authorizations.
    result-%update                = if_abap_behv=>auth-allowed.
    result-%action-postcreditnote = if_abap_behv=>auth-allowed.
  ENDMETHOD.


  METHOD postcreditnote.
    DATA: lt_valid_invoices TYPE TABLE FOR READ RESULT zi_settled_vfy\\settledvfy,
          lt_upd_vfy        TYPE TABLE FOR UPDATE zi_settled_vfy.

    CLEAR: mt_pending_je, mt_posted_je.
    DATA(lv_today) = cl_abap_context_info=>get_system_date( ).

    " 1. Read selected records from ZI_SETTLED_VFY
    READ ENTITIES OF zi_settled_vfy IN LOCAL MODE
      ENTITY settledvfy
        ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(lt_invoices).

    LOOP AT lt_invoices INTO DATA(ls_inv).

      " Validation 1: Prevent duplicate Credit Note posting
      IF ls_inv-cddocno IS NOT INITIAL.
        APPEND VALUE #( %tky = ls_inv-%tky ) TO failed-settledvfy.
        APPEND VALUE #(
          %tky = ls_inv-%tky
          %msg = new_message_with_text(
                   severity = if_abap_behv_message=>severity-error
                   text     = |Credit Note { ls_inv-cddocno } already posted for Invoice { ls_inv-invdocno }.| )
        ) TO reported-settledvfy.
        CONTINUE.
      ENDIF.

      " Validation 2: Ensure discount amount > 0
      DATA(lv_disc_amt) = COND decfloat34(
        WHEN ls_inv-totaldiscount > 0        THEN ls_inv-totaldiscount
        WHEN ls_inv-manualdiscountamount > 0 THEN ls_inv-manualdiscountamount
        ELSE ls_inv-basicdiscount + ls_inv-adddiscount
      ).

      IF lv_disc_amt <= 0.
        APPEND VALUE #( %tky = ls_inv-%tky ) TO failed-settledvfy.
        APPEND VALUE #(
          %tky = ls_inv-%tky
          %msg = new_message_with_text(
                   severity = if_abap_behv_message=>severity-error
                   text     = |Calculated discount amount must be greater than 0 for Invoice { ls_inv-invdocno }.| )
        ) TO reported-settledvfy.
        CONTINUE.
      ENDIF.

      " Format Customer Code (pad leading zeros if numeric)
      DATA(lv_kunnr) = CONV kunnr( ls_inv-customercode ).
      IF lv_kunnr CO '0123456789 '.
        lv_kunnr = |{ lv_kunnr ALPHA = IN }|.
      ENDIF.

      APPEND ls_inv TO lt_valid_invoices.
      DATA(lv_idx) = lines( lt_valid_invoices ).

      " 2. Queue validated invoice for FINALIZE (postjournalentry)
      APPEND VALUE #(
        tky      = ls_inv-%tky
        cid      = |CD_{ lv_idx }|
        comp     = ls_inv-companycode
        customer = lv_kunnr
        inv_doc  = ls_inv-invdocno
        currency = ls_inv-companycodecurrency
        amount   = lv_disc_amt
      ) TO mt_pending_je.

      " Touch entity so RAP triggers ON SAVE determination (postjournalentry) and save_modified
      APPEND VALUE #(
        %tky          = ls_inv-%tky
        cdpostingdate = lv_today
        cdfiscalyear  = lv_today(4)
      ) TO lt_upd_vfy.

    ENDLOOP.

    IF lt_upd_vfy IS NOT INITIAL.
      MODIFY ENTITIES OF zi_settled_vfy IN LOCAL MODE
        ENTITY settledvfy
          UPDATE FIELDS ( cdpostingdate cdfiscalyear )
          WITH lt_upd_vfy.
    ENDIF.

    result = VALUE #( FOR ls_res IN lt_valid_invoices ( %tky = ls_res-%tky %param = ls_res ) ).
  ENDMETHOD.


  METHOD postjournalentry.
    " Runs in FINALIZE phase -> legal phase for SAVE ACTION I_JournalEntryTP~Post
    DATA: lt_post    TYPE TABLE FOR ACTION IMPORT i_journalentrytp~post,
          ls_post    LIKE LINE OF lt_post,
          ls_gl_item LIKE LINE OF ls_post-%param-_glitems,
          ls_ar_item LIKE LINE OF ls_post-%param-_aritems.

    " Only execute when triggered via postCreditNote action
    IF mt_pending_je IS INITIAL.
      RETURN.
    ENDIF.

    CLEAR mt_posted_je.

    DATA(lv_today)  = cl_abap_context_info=>get_system_date( ).
    DATA(lv_user)   = cl_abap_context_info=>get_user_technical_name( ).
    DATA(lv_gl_acc) = CONV saknr( '0052400012' ). " Rebate / Cash Discount G/L Account

    " 1. Build I_JournalEntryTP~Post payload
    LOOP AT mt_pending_je INTO DATA(ls_pend).
      CLEAR: ls_post, ls_gl_item, ls_ar_item.

      ls_post-%cid                                = ls_pend-cid.
      ls_post-%param-companycode                  = ls_pend-comp.
      ls_post-%param-documentdate                 = lv_today.
      ls_post-%param-postingdate                  = lv_today.
      ls_post-%param-accountingdocumenttype       = 'DG'. " Customer Credit Memo
      ls_post-%param-businesstransactiontype      = 'RFBU'.
      ls_post-%param-createdbyuser                = lv_user.
      ls_post-%param-accountingdocumentheadertext = |Early Settl Disc { ls_pend-inv_doc }|.
      ls_post-%param-documentreferenceid          = ls_pend-inv_doc.

      " Item 1: G/L Debit Line (Cash Discount Expense)
      ls_gl_item-glaccountlineitem = '000001'.
      ls_gl_item-glaccount         = lv_gl_acc.
      ls_gl_item-documentitemtext  = |CD Rebate Inv { ls_pend-inv_doc }|.
      ls_gl_item-_currencyamount   = VALUE #(
        (
          currencyrole           = '00'
          currency               = ls_pend-currency
          journalentryitemamount = ls_pend-amount
        )
      ).
      APPEND ls_gl_item TO ls_post-%param-_glitems.

      " Item 2: Customer Credit Line (AR)
      ls_ar_item-glaccountlineitem = '000002'.
      ls_ar_item-customer          = ls_pend-customer.
      ls_ar_item-documentitemtext  = |CD Credit Memo { ls_pend-inv_doc }|.
      ls_ar_item-_currencyamount   = VALUE #(
        (
          currencyrole           = '00'
          currency               = ls_pend-currency
          journalentryitemamount = ls_pend-amount * -1
        )
      ).
      APPEND ls_ar_item TO ls_post-%param-_aritems.

      APPEND ls_post TO lt_post.
    ENDLOOP.

    " 2. Execute Save Action I_JournalEntryTP~Post (permitted in FINALIZE)
    MODIFY ENTITIES OF i_journalentrytp PRIVILEGED
      ENTITY journalentry
        EXECUTE post FROM lt_post
      MAPPED   DATA(ls_je_mapped)
      FAILED   DATA(ls_je_failed)
      REPORTED DATA(ls_je_reported).

    " 3. Forward any FI validation/posting errors directly to Fiori UI
    IF ls_je_failed-journalentry IS NOT INITIAL.
      LOOP AT ls_je_reported-journalentry INTO DATA(ls_rep_je) WHERE %msg IS NOT INITIAL.
        APPEND VALUE #( %msg = ls_rep_je-%msg ) TO reported-settledvfy.
      ENDLOOP.

      LOOP AT ls_je_reported-%other INTO DATA(lo_other_msg).
        APPEND VALUE #( %msg = lo_other_msg ) TO reported-settledvfy.
      ENDLOOP.

      IF reported-settledvfy IS INITIAL.
        APPEND VALUE #(
          %msg = new_message_with_text(
                   severity = if_abap_behv_message=>severity-error
                   text     = 'Journal Entry posting failed. Check Posting Period, G/L 52400012 account assignment (Cost/Profit Center), or Tax Code.' )
        ) TO reported-settledvfy.
      ENDIF.

      CLEAR mt_pending_je.
      RETURN.
    ENDIF.

    " 4. Map %pid back to each invoice key using %cid for save_modified
    LOOP AT mt_pending_je INTO ls_pend.
      READ TABLE ls_je_mapped-journalentry INTO DATA(ls_created_je)
        WITH KEY %cid = ls_pend-cid.
      IF sy-subrc = 0.
        APPEND VALUE #(
          tky    = ls_pend-tky
          je_pid = ls_created_je-%pid
        ) TO mt_posted_je.
      ENDIF.
    ENDLOOP.

    CLEAR mt_pending_je.
  ENDMETHOD.

ENDCLASS.


CLASS lsc_settledvfy DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.
ENDCLASS.


CLASS lsc_settledvfy IMPLEMENTATION.

  METHOD save_modified.
    IF lhc_settledvfy=>mt_posted_je IS INITIAL.
      RETURN.
    ENDIF.

    DATA(lv_today) = cl_abap_context_info=>get_system_date( ).

    " Convert late-numbered %pid to final FI Accounting Document Number & persist to zcd_settled_vfy
    LOOP AT lhc_settledvfy=>mt_posted_je INTO DATA(ls_posted).
      CONVERT KEY OF i_journalentrytp
        FROM ls_posted-je_pid
        TO DATA(ls_final_je_key).

      IF ls_final_je_key-accountingdocument IS NOT INITIAL.
        UPDATE zcd_settled_vfy
          SET cd_doc_no       = @ls_final_je_key-accountingdocument,
              cd_fiscal_year  = @ls_final_je_key-fiscalyear,
              cd_posting_date = @lv_today,
              cd_status       = 'P'
          WHERE company_code      = @ls_posted-tky-companycode
            AND clear_fiscal_year = @ls_posted-tky-clearingfiscalyear
            AND clearing_document = @ls_posted-tky-clearingdocument
            AND line_fiscal_year  = @ls_posted-tky-linefiscalyear
            AND line_document     = @ls_posted-tky-linedocument
            AND line_item         = @ls_posted-tky-lineitem.
      ENDIF.
    ENDLOOP.

    CLEAR lhc_settledvfy=>mt_posted_je.
  ENDMETHOD.

ENDCLASS.
