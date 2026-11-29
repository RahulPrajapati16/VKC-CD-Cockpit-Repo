CLASS zcl_delete_settled_vfy DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.



CLASS ZCL_DELETE_SETTLED_VFY IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.

    DATA : lv_deleted   TYPE i,
           lv_remaining TYPE i,
           lv_total     TYPE i.

    SELECT COUNT( * ) FROM zcd_settled_vfy INTO @lv_total.

    DELETE FROM zcd_settled_vfy.

    lv_deleted = sy-dbcnt.

    SELECT COUNT( * )
      FROM zcd_settled_vfy
      INTO @lv_remaining.

    "Display execution result
    out->write( |Records deleted from ZCD_SETTLED_VFY: { lv_deleted }| ).

    out->write( |Remaining records: { lv_remaining }| ).

    IF lv_remaining = 0.
      out->write( |SUCCESS: Table is now empty.| ).
    ELSE.
      out->write( |WARNING: Some records are still present.| ).
    ENDIF.

  ENDMETHOD.
ENDCLASS.
