CLASS zcl_insert_seq_btn DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

ENDCLASS.



CLASS ZCL_INSERT_SEQ_BTN IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.

    "I = INSERT
    "U = UPDATE
    "D = DELETE

    DATA lv_operation TYPE c LENGTH 1 VALUE 'I'.

    DATA:
      lv_created_at        TYPE abp_creation_tstmpl,
      lv_last_changed_at   TYPE abp_lastchange_tstmpl,
      lv_local_last_change TYPE abp_locinst_lastchange_tstmpl.

    DATA lt_data TYPE STANDARD TABLE OF zcd_seq_btn.

    "Get current timestamp
    GET TIME STAMP FIELD lv_created_at.

    lv_last_changed_at   = lv_created_at.
    lv_local_last_change = lv_created_at.

    "Prepare data
    lt_data = VALUE #(

      ( client = '100'
        btn_id = 'BTN_A'
        seq_num = 1
        btn_name = 'Start'
        btn_desc = 'Start'
        is_active = 'X' )

      ( client = '100'
        btn_id = 'BTN_B'
        seq_num = 2
        btn_name = 'Master Data'
        btn_desc = 'Master Data'
        is_active = 'X' )

      ( client = '100'
        btn_id = 'BTN_C'
        seq_num = 3
        btn_name = 'Basic Discount'
        btn_desc = 'Basic Discount'
        is_active = 'X' )

      ( client = '100'
        btn_id = 'BTN_D'
        seq_num = 4
        btn_name = 'Cluster'
        btn_desc = 'Cluster'
        is_active = 'X' )

      ( client = '100'
        btn_id = 'BTN_E'
        seq_num = 5
        btn_name = 'Add. Discount'
        btn_desc = 'Add. Discount'
        is_active = 'X' )

      ( client = '100'
        btn_id = 'BTN_F'
        seq_num = 6
        btn_name = 'CD Posting'
        btn_desc = 'CD Posting'
        is_active = 'X' )

      ( client = '100'
        btn_id = 'BTN_G'
        seq_num = 7
        btn_name = 'End'
        btn_desc = 'End'
        is_active = 'X' )

    ).

    CASE lv_operation.

        "----------------------------------
        " INSERT
        "----------------------------------
      WHEN 'I'.

        LOOP AT lt_data ASSIGNING FIELD-SYMBOL(<ls_insert>).

          <ls_insert>-created_by         = sy-uname.
          <ls_insert>-created_at         = lv_created_at.
          <ls_insert>-last_changed_by    = sy-uname.
          <ls_insert>-last_changed_at    = lv_last_changed_at.
          <ls_insert>-local_last_changed = lv_local_last_change.

        ENDLOOP.

        INSERT zcd_seq_btn FROM TABLE @lt_data.

        IF sy-subrc = 0.
          out->write( 'INSERT: Records inserted successfully.' ).
        ELSE.
          out->write( 'INSERT: Failed. Check duplicate keys.' ).
        ENDIF.


        "----------------------------------
        " UPDATE
        "----------------------------------
      WHEN 'U'.

        LOOP AT lt_data INTO DATA(ls_data).

          UPDATE zcd_seq_btn
            SET seq_num           = @ls_data-seq_num,
                btn_name          = @ls_data-btn_name,
                btn_desc          = @ls_data-btn_desc,
                is_active         = @ls_data-is_active,
                created_by        = @ls_data-created_by,
                created_at        = @ls_data-created_at,
                last_changed_by   = @sy-uname,
                local_last_changed = @lv_local_last_change,
                last_changed_at   = @lv_last_changed_at
            WHERE "client = @ls_data-client
              btn_id = @ls_data-btn_id.

        ENDLOOP.

        out->write( 'UPDATE: Update process completed.' ).


        "----------------------------------
        " DELETE
        "----------------------------------
      WHEN 'D'.

        DELETE FROM zcd_seq_btn
          WHERE "client = '100'
            btn_id IN (
              'BTN_A',
              'BTN_B',
              'BTN_C',
              'BTN_D',
              'BTN_E',
              'BTN_F',
              'BTN_G'
            ).

        out->write( 'DELETE: Delete process completed.' ).


      WHEN OTHERS.

        out->write( 'Invalid operation. Use I, U or D.' ).

    ENDCASE.

  ENDMETHOD.
ENDCLASS.
