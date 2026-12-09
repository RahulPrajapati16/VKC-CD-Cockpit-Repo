CLASS lhc_settledvfy DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PUBLIC SECTION.
    TYPES: tt_tky TYPE TABLE FOR KEY OF zi_settled_vfy,

           BEGIN OF ty_pending_je,
             tky_list       TYPE tt_tky,
             cid            TYPE abp_behv_cid,
             comp           TYPE bukrs,
             customer       TYPE kunnr,
             inv_doc        TYPE zi_settled_vfy-invdocno,
             currency       TYPE waers,
             amount         TYPE decfloat34,
             posting_date   TYPE d,
             header_text    TYPE c LENGTH 25,
             doc_type         TYPE d_journalentrypostparameter-accountingdocumenttype,
             gl_account       TYPE d_journalentrypostglitemp-glaccount,
             round_gl_account TYPE d_journalentrypostglitemp-glaccount,
             business_place   TYPE d_journalentrypostglitemp-businessplace,
             cost_center    TYPE d_journalentrypostglitemp-costcenter,
             profit_center  TYPE d_journalentrypostglitemp-profitcenter,
           END OF ty_pending_je,

           BEGIN OF ty_posted_je,
             tky_list     TYPE tt_tky,
             posting_date TYPE d,
             je_pid       TYPE abp_behv_pid,
           END OF ty_posted_je.

    CLASS-DATA: mt_pending_je TYPE STANDARD TABLE OF ty_pending_je WITH EMPTY KEY,
                mt_posted_je  TYPE STANDARD TABLE OF ty_posted_je  WITH EMPTY KEY.

  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      REQUEST requested_authorizations FOR settledvfy RESULT result.

    METHODS postcreditnote FOR MODIFY
      IMPORTING keys FOR ACTION settledvfy~postcreditnote RESULT result.

    METHODS postcreditnote_bulk FOR MODIFY
      IMPORTING keys FOR ACTION settledvfy~postcreditnotebulk.

    METHODS postjournalentry FOR DETERMINE ON SAVE
      IMPORTING keys FOR settledvfy~postjournalentry.
ENDCLASS.


CLASS lhc_settledvfy IMPLEMENTATION.

  METHOD get_global_authorizations.
    result-%update                    = if_abap_behv=>auth-allowed.
    result-%action-postcreditnote     = if_abap_behv=>auth-allowed.
    result-%action-postcreditnotebulk = if_abap_behv=>auth-allowed.
  ENDMETHOD.


  METHOD postcreditnote.
    DATA: lt_valid_invoices TYPE TABLE FOR READ RESULT zi_settled_vfy\\settledvfy,
          lt_upd_vfy        TYPE TABLE FOR UPDATE zi_settled_vfy,
          ls_defaults       TYPE zcl_cd_je_poster=>ty_posting_defaults,
          lv_resolve_err    TYPE string.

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

      " 2. Resolve master values (Doc Type, G/L Account, Business Place, Cost Center, Profit Center)
      DATA(lv_cluster) = COND #(
        WHEN ls_inv-manualcluster IS NOT INITIAL THEN ls_inv-manualcluster
        ELSE ls_inv-clustergrp
      ).

      DATA(lv_effective_bp_s) = COND d_journalentrypostglitemp-businessplace(
        WHEN ls_inv-manualbusinessplace IS NOT INITIAL THEN to_upper( ls_inv-manualbusinessplace )
        ELSE ls_inv-businessplace
      ).

      zcl_cd_je_poster=>resolve_posting_defaults(
        EXPORTING
          iv_company_code   = ls_inv-companycode
          iv_inv_doc_no     = ls_inv-invdocno
          iv_fiscal_year    = ls_inv-linefiscalyear
          iv_billing_doc    = ls_inv-billingdocreferencedoc
          iv_business_place = lv_effective_bp_s
          iv_cluster_code   = lv_cluster
        IMPORTING
          es_defaults       = ls_defaults
          ev_error          = lv_resolve_err ).

      IF lv_resolve_err IS NOT INITIAL.
        APPEND VALUE #( %tky = ls_inv-%tky ) TO failed-settledvfy.
        APPEND VALUE #(
          %tky = ls_inv-%tky
          %msg = new_message_with_text(
                   severity = if_abap_behv_message=>severity-error
                   text     = lv_resolve_err )
        ) TO reported-settledvfy.
        CONTINUE.
      ENDIF.

      APPEND ls_inv TO lt_valid_invoices.
      DATA(lv_idx) = lines( lt_valid_invoices ).

      " 3. Queue validated invoice for FINALIZE (postjournalentry)
      APPEND VALUE #(
        tky_list       = VALUE #( ( CORRESPONDING #( ls_inv-%tky ) ) )
        cid            = |CD_{ lv_idx }|
        comp           = ls_inv-companycode
        customer       = lv_kunnr
        inv_doc        = ls_inv-invdocno
        currency       = ls_inv-companycodecurrency
        amount         = lv_disc_amt
        posting_date   = lv_today
        doc_type       = ls_defaults-doc_type
        gl_account     = ls_defaults-gl_account
        business_place = ls_defaults-business_place
        cost_center    = ls_defaults-cost_center
        profit_center  = ls_defaults-profit_center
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


  METHOD postcreditnote_bulk.
    TYPES: BEGIN OF ty_req_key,
             companycode        TYPE bukrs,
             clearingfiscalyear TYPE gjahr,
             clearingdocument   TYPE belnr_d,
             linefiscalyear     TYPE gjahr,
             linedocument       TYPE belnr_d,
             lineitem           TYPE buzei,
           END OF ty_req_key,
           tt_req_keys TYPE STANDARD TABLE OF ty_req_key WITH EMPTY KEY.

    DATA: lt_req_keys    TYPE tt_req_keys,
          lt_read_key    TYPE TABLE FOR READ IMPORT zi_settled_vfy,
          lt_upd_vfy     TYPE TABLE FOR UPDATE zi_settled_vfy,
          ls_defaults    TYPE zcl_cd_je_poster=>ty_posting_defaults,
          lv_resolve_err TYPE string.

    CLEAR: mt_pending_je, mt_posted_je.

    READ TABLE keys INTO DATA(ls_param_row) INDEX 1.
    IF sy-subrc <> 0 OR ls_param_row-%param-selectedkeysjson IS INITIAL.
      RETURN.
    ENDIF.

    DATA(lv_today) = cl_abap_context_info=>get_system_date( ).
    DATA(lv_post_date) = ls_param_row-%param-postingdate.
    IF lv_post_date IS INITIAL.
      lv_post_date = lv_today.
    ELSEIF lv_post_date > lv_today.
      APPEND VALUE #(
        %msg = new_message_with_text(
                 severity = if_abap_behv_message=>severity-error
                 text     = 'Future posting date is not allowed for Credit Note posting.' )
      ) TO reported-settledvfy.
      RETURN.
    ENDIF.
    DATA lv_header_txt TYPE c LENGTH 25.
    lv_header_txt = ls_param_row-%param-headertext.

    TRY.
        DATA(lv_keys_json_upper) = to_upper( ls_param_row-%param-selectedkeysjson ).
        xco_cp_json=>data->from_string( lv_keys_json_upper )->write_to( REF #( lt_req_keys ) ).
      CATCH cx_root.
        APPEND VALUE #(
          %msg = new_message_with_text(
                   severity = if_abap_behv_message=>severity-error
                   text     = 'Invalid selected records payload for Credit Note posting.' )
        ) TO reported-settledvfy.
        RETURN.
    ENDTRY.

    LOOP AT lt_req_keys INTO DATA(ls_rk).
      APPEND VALUE #(
        companycode        = ls_rk-companycode
        clearingfiscalyear = ls_rk-clearingfiscalyear
        clearingdocument   = ls_rk-clearingdocument
        linefiscalyear     = ls_rk-linefiscalyear
        linedocument       = ls_rk-linedocument
        lineitem           = ls_rk-lineitem
      ) TO lt_read_key.
    ENDLOOP.

    IF lt_read_key IS INITIAL.
      RETURN.
    ENDIF.

    READ ENTITIES OF zi_settled_vfy IN LOCAL MODE
      ENTITY settledvfy
        ALL FIELDS WITH lt_read_key
      RESULT DATA(lt_invoices).

    LOOP AT lt_invoices INTO DATA(ls_inv).

      IF ls_inv-cddocno IS NOT INITIAL.
        APPEND VALUE #(
          %msg = new_message_with_text(
                   severity = if_abap_behv_message=>severity-error
                   text     = |Credit Note { ls_inv-cddocno } already posted for Invoice { ls_inv-invdocno }.| )
        ) TO reported-settledvfy.
        CLEAR mt_pending_je.
        RETURN.
      ENDIF.

      DATA(lv_disc_amt) = COND decfloat34(
        WHEN ls_inv-totaldiscount > 0        THEN ls_inv-totaldiscount
        WHEN ls_inv-manualdiscountamount > 0 THEN ls_inv-manualdiscountamount
        ELSE ls_inv-basicdiscount + ls_inv-adddiscount
      ).

      IF lv_disc_amt <= 0.
        APPEND VALUE #(
          %msg = new_message_with_text(
                   severity = if_abap_behv_message=>severity-error
                   text     = |Calculated discount amount must be greater than 0 for Invoice { ls_inv-invdocno }.| )
        ) TO reported-settledvfy.
        CLEAR mt_pending_je.
        RETURN.
      ENDIF.

      DATA(lv_kunnr) = CONV kunnr( ls_inv-customercode ).
      IF lv_kunnr CO '0123456789 '.
        lv_kunnr = |{ lv_kunnr ALPHA = IN }|.
      ENDIF.

      DATA(lv_cluster) = COND #(
        WHEN ls_inv-manualcluster IS NOT INITIAL THEN ls_inv-manualcluster
        ELSE ls_inv-clustergrp
      ).

      DATA(lv_effective_bp) = COND d_journalentrypostglitemp-businessplace(
        WHEN ls_inv-manualbusinessplace IS NOT INITIAL THEN to_upper( ls_inv-manualbusinessplace )
        ELSE ls_inv-businessplace
      ).

      zcl_cd_je_poster=>resolve_posting_defaults(
        EXPORTING
          iv_company_code   = ls_inv-companycode
          iv_inv_doc_no     = ls_inv-invdocno
          iv_fiscal_year    = ls_inv-linefiscalyear
          iv_billing_doc    = ls_inv-billingdocreferencedoc
          iv_business_place = lv_effective_bp
          iv_cluster_code   = lv_cluster
        IMPORTING
          es_defaults       = ls_defaults
          ev_error          = lv_resolve_err ).

      IF lv_resolve_err IS NOT INITIAL.
        APPEND VALUE #(
          %msg = new_message_with_text(
                   severity = if_abap_behv_message=>severity-error
                   text     = lv_resolve_err )
        ) TO reported-settledvfy.
        CLEAR mt_pending_je.
        RETURN.
      ENDIF.

      DATA(lv_group_bp) = COND #(
        WHEN lv_effective_bp IS NOT INITIAL THEN lv_effective_bp
        ELSE ls_defaults-business_place
      ).

      READ TABLE mt_pending_je ASSIGNING FIELD-SYMBOL(<fs_grp>)
        WITH KEY comp           = ls_inv-companycode
                 customer       = lv_kunnr
                 business_place = lv_group_bp.

      IF sy-subrc = 0.
        <fs_grp>-amount = <fs_grp>-amount + lv_disc_amt.
        APPEND CORRESPONDING #( ls_inv-%tky ) TO <fs_grp>-tky_list.
      ELSE.
        DATA(lv_idx) = lines( mt_pending_je ) + 1.
        APPEND VALUE #(
          tky_list       = VALUE #( ( CORRESPONDING #( ls_inv-%tky ) ) )
          cid            = |CD_{ lv_idx }|
          comp           = ls_inv-companycode
          customer       = lv_kunnr
          inv_doc        = ls_inv-invdocno
          currency       = ls_inv-companycodecurrency
          amount         = lv_disc_amt
          posting_date   = lv_post_date
          header_text    = lv_header_txt
          doc_type         = ls_defaults-doc_type
          gl_account       = ls_defaults-gl_account
          round_gl_account = ls_defaults-round_gl_account
          business_place   = lv_group_bp
          cost_center    = ls_defaults-cost_center
          profit_center  = ls_defaults-profit_center
        ) TO mt_pending_je.
      ENDIF.

      APPEND VALUE #(
        %tky          = ls_inv-%tky
        cdpostingdate = lv_post_date
        cdfiscalyear  = lv_post_date(4)
      ) TO lt_upd_vfy.

    ENDLOOP.

    IF lt_upd_vfy IS NOT INITIAL.
      MODIFY ENTITIES OF zi_settled_vfy IN LOCAL MODE
        ENTITY settledvfy
          UPDATE FIELDS ( cdpostingdate cdfiscalyear )
          WITH lt_upd_vfy.
    ENDIF.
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

    DATA(lv_today) = cl_abap_context_info=>get_system_date( ).
    DATA(lv_user)  = cl_abap_context_info=>get_user_technical_name( ).

    " 1. Build I_JournalEntryTP~Post payload using master-resolved values
    LOOP AT mt_pending_je INTO DATA(ls_pend).
      CLEAR: ls_post, ls_gl_item, ls_ar_item.

      DATA(lv_doc_date) = COND d(
        WHEN ls_pend-posting_date IS NOT INITIAL THEN ls_pend-posting_date
        ELSE lv_today
      ).
      DATA(lv_hdr_text) = COND #(
        WHEN ls_pend-header_text IS NOT INITIAL THEN ls_pend-header_text
        ELSE |Early Settl Disc { ls_pend-inv_doc }|
      ).

      ls_post-%cid                                = ls_pend-cid.
      ls_post-%param-companycode                  = ls_pend-comp.
      ls_post-%param-documentdate                 = lv_doc_date.
      ls_post-%param-postingdate                  = lv_doc_date.
      ls_post-%param-accountingdocumenttype       = ls_pend-doc_type.
      ls_post-%param-businesstransactiontype      = 'RFBU'.
      ls_post-%param-createdbyuser                = lv_user.
      ls_post-%param-accountingdocumentheadertext = lv_hdr_text.
      ls_post-%param-documentreferenceid          = lv_hdr_text.

      " Round Off calculation (0 decimals, half up)
      DATA(lv_rounded_amt) = round( val = ls_pend-amount dec = 0 mode = cl_abap_math=>round_half_up ).
      DATA(lv_round_diff)  = lv_rounded_amt - ls_pend-amount.
      DATA(lv_ar_amt)      = ls_pend-amount.
      DATA(lv_round_gl)    = ls_pend-round_gl_account.

      IF lv_round_diff <> 0 AND lv_round_gl IS NOT INITIAL.
        lv_ar_amt = lv_rounded_amt.
      ENDIF.

      " Item 1: G/L Debit Line (Cash Discount Expense)
      ls_gl_item-glaccountlineitem = '000001'.
      ls_gl_item-glaccount         = ls_pend-gl_account.
      ls_gl_item-costcenter        = ls_pend-cost_center.
      ls_gl_item-profitcenter      = ls_pend-profit_center.
      ls_gl_item-businessplace             = ls_pend-business_place.
      ls_gl_item-documentitemtext          = |CD Rebate Inv { ls_pend-inv_doc }|.
      ls_gl_item-yy1_b1_fullreference_cob  = lv_hdr_text.
      ls_gl_item-_currencyamount   = VALUE #(
        (
          currencyrole           = '00'
          currency               = ls_pend-currency
          journalentryitemamount = ls_pend-amount
        )
      ).
      APPEND ls_gl_item TO ls_post-%param-_glitems.

      " Item 2: Round Off G/L Line (if rounding difference <> 0 and Round Off G/L exists)
      IF lv_round_diff <> 0 AND lv_round_gl IS NOT INITIAL.
        CLEAR ls_gl_item.
        ls_gl_item-glaccountlineitem = '000002'.
        ls_gl_item-glaccount         = lv_round_gl.
        ls_gl_item-costcenter        = ls_pend-cost_center.
        ls_gl_item-profitcenter      = ls_pend-profit_center.
        ls_gl_item-businessplace             = ls_pend-business_place.
        ls_gl_item-documentitemtext          = 'Round Off'.
        ls_gl_item-yy1_b1_fullreference_cob  = lv_hdr_text.
        ls_gl_item-_currencyamount   = VALUE #(
          (
            currencyrole           = '00'
            currency               = ls_pend-currency
            journalentryitemamount = lv_round_diff
          )
        ).
        APPEND ls_gl_item TO ls_post-%param-_glitems.
      ENDIF.

      " Item 3: Customer Credit Line (AR - Rounded Document Amount)
      ls_ar_item-glaccountlineitem = COND #( WHEN lv_round_diff <> 0 AND lv_round_gl IS NOT INITIAL THEN '000003' ELSE '000002' ).
      ls_ar_item-customer          = ls_pend-customer.
      ls_ar_item-businessplace     = ls_pend-business_place.
      ls_ar_item-documentitemtext  = |CD Credit Memo { ls_pend-inv_doc }|.
      ls_ar_item-_currencyamount   = VALUE #(
        (
          currencyrole           = '00'
          currency               = ls_pend-currency
          journalentryitemamount = lv_ar_amt * -1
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
                   text     = 'Journal Entry posting failed. Check Posting Period, G/L Account assignment (Cost/Profit Center), Business Place, or Tax Code.' )
        ) TO reported-settledvfy.
      ENDIF.

      CLEAR mt_pending_je.
      RETURN.
    ENDIF.

    " 4. Map %pid back to each invoice group using %cid for save_modified
    LOOP AT mt_pending_je INTO ls_pend.
      READ TABLE ls_je_mapped-journalentry INTO DATA(ls_created_je)
        WITH KEY %cid = ls_pend-cid.
      IF sy-subrc = 0.
        APPEND VALUE #(
          tky_list     = ls_pend-tky_list
          posting_date = COND #( WHEN ls_pend-posting_date IS NOT INITIAL THEN ls_pend-posting_date ELSE lv_today )
          je_pid       = ls_created_je-%pid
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

    " Convert late-numbered %pid to final FI Accounting Document Number & persist to all rows in group
    LOOP AT lhc_settledvfy=>mt_posted_je INTO DATA(ls_posted).
      CONVERT KEY OF i_journalentrytp
        FROM ls_posted-je_pid
        TO DATA(ls_final_je_key).

      IF ls_final_je_key-accountingdocument IS NOT INITIAL.
        DATA(lv_post_date) = COND d(
          WHEN ls_posted-posting_date IS NOT INITIAL THEN ls_posted-posting_date
          ELSE lv_today
        ).
        LOOP AT ls_posted-tky_list INTO DATA(ls_tky).
          UPDATE zcd_settled_vfy
            SET cd_doc_no       = @ls_final_je_key-accountingdocument,
                cd_fiscal_year  = @ls_final_je_key-fiscalyear,
                cd_posting_date = @lv_post_date,
                cd_status       = 'P'
            WHERE company_code      = @ls_tky-companycode
              AND clear_fiscal_year = @ls_tky-clearingfiscalyear
              AND clearing_document = @ls_tky-clearingdocument
              AND line_fiscal_year  = @ls_tky-linefiscalyear
              AND line_document     = @ls_tky-linedocument
              AND line_item         = @ls_tky-lineitem.
        ENDLOOP.
      ENDIF.
    ENDLOOP.

    CLEAR lhc_settledvfy=>mt_posted_je.
  ENDMETHOD.

ENDCLASS.
