
CLASS zcl_update_settled_verify DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

ENDCLASS.



CLASS zcl_update_settled_verify IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.

    DATA:
      lv_today                TYPE d,
      lv_current_month_start  TYPE d,
      lv_previous_month_start TYPE d,
      lv_previous_month_end   TYPE d.

    DATA:
      lt_create TYPE TABLE FOR CREATE
        zi_settled_vfy.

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
    " 3. Prepare target CREATE records
    "--------------------------------------------------

    LOOP AT lt_source INTO DATA(ls_source).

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

    "--------------------------------------------------
    " 4. Create records using RAP EML
    "--------------------------------------------------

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

      FAILED DATA(lt_failed)
      REPORTED DATA(lt_reported).

    "--------------------------------------------------
    " 5. Commit RAP transaction
    "--------------------------------------------------

    COMMIT ENTITIES RESPONSE OF zi_settled_vfy

*      RESPONSE OF zi_settled_vfy

      FAILED DATA(lt_commit_failed)
      REPORTED DATA(lt_commit_reported).

    "--------------------------------------------------
    " 6. Display execution result
    "--------------------------------------------------

    out->write( ' ' ).
    out->write( '========== EXECUTION RESULT ==========' ).

    out->write(
      |Total source records : { lines( lt_source ) }|
    ).

    out->write(
      |Records submitted   : { lines( lt_create ) }|
    ).

    out->write( ' ' ).

    out->write( 'RAP CREATE FAILED:' ).
    out->write( data = lt_failed ).

    out->write( 'RAP CREATE REPORTED:' ).
    out->write( data = lt_reported ).

    out->write( 'COMMIT FAILED:' ).
    out->write( data = lt_commit_failed ).

    out->write( 'COMMIT REPORTED:' ).
    out->write( data = lt_commit_reported ).

    out->write( '========================================' ).

  ENDMETHOD.
ENDCLASS.
