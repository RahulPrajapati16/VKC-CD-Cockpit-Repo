
CLASS zcl_update_settled_verify DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    CLASS-METHODS build_unique_key
      IMPORTING
        iv_company_code TYPE simple
        iv_clear_fy     TYPE simple
        iv_clear_doc    TYPE simple
        iv_line_fy      TYPE simple
        iv_line_doc     TYPE simple
        iv_line_item    TYPE simple
        iv_inv_doc      TYPE simple
      RETURNING
        VALUE(rv_key)   TYPE string.

ENDCLASS.



CLASS zcl_update_settled_verify IMPLEMENTATION.


  METHOD build_unique_key.
    DATA(lv_comp)    = condense( |{ iv_company_code }| ).
    DATA(lv_line_fy) = condense( |{ iv_line_fy }| ).
    DATA(lv_inv)     = condense( COND string(
                         WHEN iv_inv_doc IS NOT INITIAL THEN |{ iv_inv_doc }|
                         ELSE |{ iv_line_doc }| ) ).

    IF lv_inv IS NOT INITIAL.
      rv_key = |{ lv_comp }#{ lv_line_fy }#{ lv_inv }|.
      RETURN.
    ENDIF.

    rv_key = |{ lv_comp }#{ condense( |{ iv_clear_fy }| ) }#{ condense( |{ iv_clear_doc }| ) }#{ lv_line_fy }#{ condense( |{ iv_line_doc }| ) }#{ condense( |{ iv_line_item }| ) }|.
  ENDMETHOD.


  METHOD if_oo_adt_classrun~main.

    TYPES: BEGIN OF ty_db_key,
             company_code      TYPE zcd_settled_vfy-company_code,
             clear_fiscal_year TYPE zcd_settled_vfy-clear_fiscal_year,
             clearing_document TYPE zcd_settled_vfy-clearing_document,
             line_fiscal_year  TYPE zcd_settled_vfy-line_fiscal_year,
             line_document     TYPE zcd_settled_vfy-line_document,
             line_item         TYPE zcd_settled_vfy-line_item,
             is_any_verified   TYPE abap_bool,
           END OF ty_db_key,

           BEGIN OF ty_comp_filter,
             company_code TYPE zcd_settled_vfy-company_code,
           END OF ty_comp_filter.

    DATA:
      lv_today                TYPE d,
      lv_current_month_start  TYPE d,
      lv_previous_month_start TYPE d,
      lv_previous_month_end   TYPE d,
      lv_skip_existing        TYPE i,
      lv_skip_duplicate       TYPE i.

    DATA:
      lt_create      TYPE TABLE FOR CREATE zi_settled_vfy,
      lt_update      TYPE TABLE FOR UPDATE zi_settled_vfy,
      lt_comp_filter TYPE STANDARD TABLE OF ty_comp_filter WITH EMPTY KEY,
      lt_existing_pk TYPE HASHED TABLE OF ty_db_key
        WITH UNIQUE KEY company_code clear_fiscal_year clearing_document line_fiscal_year line_document line_item,
      lt_seen_uikeys TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.

    "--------------------------------------------------
    " 1. Calculate previous month date range
    "--------------------------------------------------

    lv_today = sy-datum.

    "First day of current month
    lv_current_month_start = lv_today.
    lv_current_month_start+6(2) = '01'.

    "Last day of previous month
    lv_previous_month_end = lv_current_month_start - 1.

    "First day of previous month
    lv_previous_month_start = lv_previous_month_end.
    lv_previous_month_start+6(2) = '01'.

    out->write( '========================================' ).
    out->write( 'POPULATE SETTLED VERIFIED INVOICES' ).
    out->write( '========================================' ).

    out->write( |Current Date : { lv_today }| ).
    out->write( |From Date    : { lv_previous_month_start }| ).
    out->write( |To Date      : { lv_previous_month_end }| ).

    "--------------------------------------------------
    " 2. Fetch records from source CDS
    "--------------------------------------------------

    SELECT FROM zc_vkc_fullysettled
      FIELDS *
      WHERE lastsettlementdate >= @lv_previous_month_start "invdate >= @lv_previous_month_start
        AND lastsettlementdate <= @lv_previous_month_end   "invdate <= @lv_previous_month_end
      INTO TABLE @DATA(lt_source).

    IF lt_source IS INITIAL.

      out->write( 'No source records found for previous month.' ).
      RETURN.

    ENDIF.

    out->write(
      |Source records found: { lines( lt_source ) }|
    ).

    "--------------------------------------------------
    " 3. Load existing records & deduplicate (DB PK + UI5 unique key)
    "--------------------------------------------------

    SORT lt_source BY companycode linefiscalyear invdocno clearingfiscalyear clearingdocument linedocument lineitem.

    lt_comp_filter = VALUE #(
      FOR GROUPS lv_comp OF <ls_src> IN lt_source
      GROUP BY ( company_code = <ls_src>-companycode )
      ( company_code = lv_comp-company_code )
    ).

    IF lt_comp_filter IS NOT INITIAL.
      SELECT company_code,
             clear_fiscal_year,
             clearing_document,
             line_fiscal_year,
             line_document,
             line_item,
             inv_doc_no,
             is_verified,
             is_manual_vfy,
             is_cluster_vfy,
             is_add_vfy
        FROM zcd_settled_vfy
        FOR ALL ENTRIES IN @lt_comp_filter
        WHERE company_code = @lt_comp_filter-company_code
        INTO TABLE @DATA(lt_existing).

      LOOP AT lt_existing INTO DATA(ls_exist).
        DATA(lv_exist_verified) = xsdbool(
          ls_exist-is_verified    = 'X' OR
          ls_exist-is_manual_vfy  = 'X' OR
          ls_exist-is_cluster_vfy = 'X' OR
          ls_exist-is_add_vfy     = 'X'
        ).

        DATA(ls_exist_pk) = VALUE ty_db_key(
          company_code      = ls_exist-company_code
          clear_fiscal_year = ls_exist-clear_fiscal_year
          clearing_document = ls_exist-clearing_document
          line_fiscal_year  = ls_exist-line_fiscal_year
          line_document     = ls_exist-line_document
          line_item         = ls_exist-line_item
          is_any_verified   = lv_exist_verified
        ).
        INSERT ls_exist_pk INTO TABLE lt_existing_pk.

        IF lv_exist_verified = abap_true.
          DATA(lv_exist_uikey) = build_unique_key(
            iv_company_code = ls_exist-company_code
            iv_clear_fy     = ls_exist-clear_fiscal_year
            iv_clear_doc    = ls_exist-clearing_document
            iv_line_fy      = ls_exist-line_fiscal_year
            iv_line_doc     = ls_exist-line_document
            iv_line_item    = ls_exist-line_item
            iv_inv_doc      = ls_exist-inv_doc_no
          ).
          INSERT lv_exist_uikey INTO TABLE lt_seen_uikeys.
        ENDIF.
      ENDLOOP.
    ENDIF.

    "--------------------------------------------------
    " 4. Prepare unique CREATE / UPDATE records
    "--------------------------------------------------

    LOOP AT lt_source INTO DATA(ls_source).

      DATA(lv_exists_in_db) = abap_false.

      READ TABLE lt_existing_pk ASSIGNING FIELD-SYMBOL(<ls_exist_pk>)
        WITH TABLE KEY
          company_code      = ls_source-companycode
          clear_fiscal_year = ls_source-clearingfiscalyear
          clearing_document = ls_source-clearingdocument
          line_fiscal_year  = ls_source-linefiscalyear
          line_document     = ls_source-linedocument
          line_item         = ls_source-lineitem.

      IF sy-subrc = 0.
        IF <ls_exist_pk>-is_any_verified = abap_true.
          lv_skip_existing = lv_skip_existing + 1.
          CONTINUE.
        ENDIF.
        lv_exists_in_db = abap_true.
      ENDIF.

      DATA(lv_src_uikey) = build_unique_key(
        iv_company_code = ls_source-companycode
        iv_clear_fy     = ls_source-clearingfiscalyear
        iv_clear_doc    = ls_source-clearingdocument
        iv_line_fy      = ls_source-linefiscalyear
        iv_line_doc     = ls_source-linedocument
        iv_line_item    = ls_source-lineitem
        iv_inv_doc      = ls_source-invdocno
      ).

      IF line_exists( lt_seen_uikeys[ table_line = lv_src_uikey ] ).
        lv_skip_duplicate = lv_skip_duplicate + 1.
        CONTINUE.
      ENDIF.

      INSERT lv_src_uikey INTO TABLE lt_seen_uikeys.

      IF lv_exists_in_db = abap_true.
        <ls_exist_pk>-is_any_verified = abap_true.

        APPEND VALUE #(
          companycode        = ls_source-companycode
          clearingfiscalyear = ls_source-clearingfiscalyear
          clearingdocument   = ls_source-clearingdocument
          linefiscalyear     = ls_source-linefiscalyear
          linedocument       = ls_source-linedocument
          lineitem           = ls_source-lineitem
          isverified         = 'X'
          ismanualverified   = 'X'
          isclusterverified  = 'X'
          isaddverified      = 'X'
        ) TO lt_update.
        CONTINUE.
      ENDIF.

      INSERT VALUE ty_db_key(
        company_code      = ls_source-companycode
        clear_fiscal_year = ls_source-clearingfiscalyear
        clearing_document = ls_source-clearingdocument
        line_fiscal_year  = ls_source-linefiscalyear
        line_document     = ls_source-linedocument
        line_item         = ls_source-lineitem
        is_any_verified   = abap_true
      ) INTO TABLE lt_existing_pk.

      DATA ls_create LIKE LINE OF lt_create.

      CLEAR ls_create.

      ls_create = CORRESPONDING #(
        ls_source
        MAPPING
          companycode                   = companycode
          clearingfiscalyear            = clearingfiscalyear
          clearingdocument              = clearingdocument
          linefiscalyear                = linefiscalyear
          linedocument                  = linedocument
          lineitem                      = lineitem
          customercode                  = customercode
          customername                  = customername
          customerstate                 = customerstate
          receiptdocno                  = receiptdocno
          manualreconcilationnumber     = manualreconcilationnumber
          salesreturnnumber             = salesreturnnumber
          receiptsettlementdate         = receiptsettlementdate
          companycodecurrency           = companycodecurrency
          receiptamount                 = receiptamount
          billingdocreferencedoc        = billingdocreferencedoc
          invdate                       = invdate
          duedate                       = duedate
          journalentrytype              = journalentrytype
          journalentrytypename          = journalentrytypename
          businessplace                 = businessplace
          invdocno                      = invdocno
          invamountbeforetax            = invamountbeforetax
          invoiceamount                 = invoiceamount
          invoicebalanceamount          = invoicebalanceamount
          settledagainstinvoices        = settledagainstinvoices
          settledagainstcreditnote      = settledagainstcreditnote
          journalentryadjusted          = journalentryadjusted
          paymentonaccount              = paymentonaccount
          earlieronaccountadjusted      = earlieronaccountadjusted
          onaccountmanualreconciliation = onaccountmanualreconciliation
          salesreturn                   = salesreturn
          clearingje                    = clearingje
          lastsettlementdate            = lastsettlementdate
          datetakenforsettlement        = datetakenforsettlement
          inv_discount                  = inv_discount
      ).

      "Set all four verification indicators to X

      ls_create-isverified        = 'X'.
      ls_create-ismanualverified  = 'X'.
      ls_create-isclusterverified = 'X'.
      ls_create-isaddverified     = 'X'.

      APPEND ls_create TO lt_create.

    ENDLOOP.

    IF lt_create IS INITIAL AND lt_update IS INITIAL.
      out->write( ' ' ).
      out->write( '========== EXECUTION RESULT ==========' ).
      out->write( |Total source records        : { lines( lt_source ) }| ).
      out->write( |Skipped (already verified)  : { lv_skip_existing }| ).
      out->write( |Skipped (duplicate UI key)  : { lv_skip_duplicate }| ).
      out->write( 'Records created             : 0' ).
      out->write( 'Records updated             : 0' ).
      out->write( '========================================' ).
      RETURN.
    ENDIF.

    "--------------------------------------------------
    " 5. Create / Update records using RAP EML
    "--------------------------------------------------

    DATA: lt_failed       TYPE RESPONSE FOR FAILED zi_settled_vfy,
          lt_reported     TYPE RESPONSE FOR REPORTED zi_settled_vfy,
          lt_upd_failed   TYPE RESPONSE FOR FAILED zi_settled_vfy,
          lt_upd_reported TYPE RESPONSE FOR REPORTED zi_settled_vfy.

    IF lt_create IS NOT INITIAL.
      MODIFY ENTITIES OF zi_settled_vfy

        ENTITY settledvfy

        CREATE AUTO FILL CID

        FIELDS (
          companycode
          clearingfiscalyear
          clearingdocument
          linefiscalyear
          linedocument
          lineitem

          customercode
          customername
          customerstate
          receiptdocno
          manualreconcilationnumber
          salesreturnnumber
          receiptsettlementdate
          companycodecurrency
          receiptamount
          billingdocreferencedoc
          invdate
          duedate
          journalentrytype
          journalentrytypename
          businessplace
          invdocno
          invamountbeforetax
          invoiceamount
          invoicebalanceamount
          settledagainstinvoices
          settledagainstcreditnote
          journalentryadjusted
          paymentonaccount
          earlieronaccountadjusted
          onaccountmanualreconciliation
          salesreturn
          clearingje
          lastsettlementdate
          datetakenforsettlement
          inv_discount

          isverified
          ismanualverified
          isclusterverified
          isaddverified
        )

        WITH lt_create

        FAILED lt_failed
        REPORTED lt_reported.
    ENDIF.

    IF lt_update IS NOT INITIAL.
      MODIFY ENTITIES OF zi_settled_vfy
        ENTITY settledvfy
        UPDATE FIELDS (
          isverified
          ismanualverified
          isclusterverified
          isaddverified
        )
        WITH lt_update
        FAILED lt_upd_failed
        REPORTED lt_upd_reported.
    ENDIF.

    "--------------------------------------------------
    " 6. Commit RAP transaction
    "--------------------------------------------------

    COMMIT ENTITIES RESPONSE OF zi_settled_vfy

*      RESPONSE OF zi_settled_vfy

      FAILED DATA(lt_commit_failed)
      REPORTED DATA(lt_commit_reported).

    "--------------------------------------------------
    " 7. Display execution result
    "--------------------------------------------------

    out->write( ' ' ).
    out->write( '========== EXECUTION RESULT ==========' ).

    out->write(
      |Total source records        : { lines( lt_source ) }|
    ).

    out->write(
      |Skipped (already verified)  : { lv_skip_existing }|
    ).

    out->write(
      |Skipped (duplicate UI key)  : { lv_skip_duplicate }|
    ).

    out->write(
      |Records created (new)       : { lines( lt_create ) }|
    ).

    out->write(
      |Records updated (verified)  : { lines( lt_update ) }|
    ).

    out->write( ' ' ).

    out->write( 'RAP CREATE FAILED:' ).
    out->write( data = lt_failed ).

    out->write( 'RAP CREATE REPORTED:' ).
    out->write( data = lt_reported ).

    out->write( 'RAP UPDATE FAILED:' ).
    out->write( data = lt_upd_failed ).

    out->write( 'RAP UPDATE REPORTED:' ).
    out->write( data = lt_upd_reported ).

    out->write( 'COMMIT FAILED:' ).
    out->write( data = lt_commit_failed ).

    out->write( 'COMMIT REPORTED:' ).
    out->write( data = lt_commit_reported ).

    out->write( '========================================' ).

  ENDMETHOD.
ENDCLASS.
