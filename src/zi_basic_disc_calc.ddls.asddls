@AbapCatalog.viewEnhancementCategory: [#NONE]

@AccessControl.authorizationCheck: #NOT_REQUIRED

@EndUserText.label: 'Basic Discount Calculation from Root Entities'

@Metadata.ignorePropagatedAnnotations: true

@ObjectModel.usageType:{

  serviceQuality: #X,

  sizeCategory: #S,

  dataClass: #MIXED

}

define view entity ZI_BASIC_DISC_CALC

  as select from zcd_settled_vfy as vfy



  // 1. Resolve Item Group & Due Days from BP Item Group Mapping

//////////////////////////////////////////////////////
//  left outer join ZI_BP_ITEM_GRP_MAP as bp
//
//    on  bp.CardCode = vfy.customer_code
//
//    and bp.IsActive = 'X'

// For Due Date From Combination Of Standard and Custom 

left outer join zi_stnd_pay_term as bp on bp.BillingDocument = vfy.billing_doc_ref

//////////////////////////////////////////////////////


  // 2. Resolve State/Region Master dynamically

  left outer join I_RegionText as reg

    on  reg.Country  = 'IN'

    and reg.Language = $session.system_language

    and (    reg.Region     = vfy.customer_state

          or reg.RegionName = vfy.customer_state )



  // 3. Buffer Days Master

  left outer join ZI_BUFFER_DAYS as buf

    on ( buf.FromDate is null or buf.FromDate = '00000000' or vfy.inv_date >= buf.FromDate )

    and ( buf.ToDate   is null or buf.ToDate   = '00000000' or vfy.inv_date <= buf.ToDate )



  // 4. Basic Discount Slab

  left outer join ZI_BASIC_DISCOUNT as slab

    on  (    slab.StateCode = vfy.customer_state

          or slab.StateCode = reg.Region

          or slab.StateCode = reg.RegionName

          or slab.StateCode = ''

          or slab.StateCode is null )

    and ( slab.FromDate is null or slab.FromDate = '00000000' or vfy.inv_date >= slab.FromDate )

    and ( slab.ToDate   is null or slab.ToDate   = '00000000' or vfy.inv_date <= slab.ToDate )

{

  key vfy.company_code                                           as CompanyCode,

  key vfy.clear_fiscal_year                                      as ClearingFiscalYear,

  key vfy.clearing_document                                      as ClearingDocument,

  key vfy.line_fiscal_year                                       as LineFiscalYear,

  key vfy.line_document                                          as LineDocument,

  key vfy.line_item                                              as LineItem,



      max( coalesce( bp.DueDays, 0 ) )                           as CustomerDueDays,



      // Computed Due Date = InvDate + DueDays

      max(

        case

          when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

            then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

          else vfy.due_date

        end

      )                                                          as ComputedDueDate,



      // Maximum discount percentages from slab

      max( coalesce( slab.Discount1, cast( 0 as abap.dec( 5, 2 ) ) ) ) as MaxDiscount1,

      max( coalesce( slab.Discount2, cast( 0 as abap.dec( 5, 2 ) ) ) ) as MaxDiscount2,

      max( coalesce( slab.Discount3, cast( 0 as abap.dec( 5, 2 ) ) ) ) as MaxDiscount3,

      max( coalesce( slab.Discount4, cast( 0 as abap.dec( 5, 2 ) ) ) ) as MaxDiscount4,

      max( coalesce( slab.Discount5, cast( 0 as abap.dec( 5, 2 ) ) ) ) as MaxDiscount5,

      max( coalesce( buf.BufferDay1, 0 ) )                              as BufferDays,



      @Semantics.amount.currencyCode: 'CompanyCodeCurrency'

      max(

        case

          when vfy.inv_amt_before_tax is not null and vfy.inv_amt_before_tax > 0

            then vfy.inv_amt_before_tax

          else coalesce( vfy.invoice_amount, cast( 0 as abap.curr( 13, 2 ) ) )

        end

      )                                                          as BaseAmount,



      vfy.company_code_curr                                      as CompanyCodeCurrency,



      // Raw Days Difference using Computed Due Date

      max(

        case

          when (

            case

              when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

              else vfy.due_date

            end

          ) is null

          or (

            case

              when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

              else vfy.due_date

            end

          ) = '00000000'

            then 0



          when ( vfy.date_taken_settle is not null and vfy.date_taken_settle <> '00000000' )

            then dats_days_between(

                   case

                     when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                       then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

                     else vfy.due_date

                   end,

                   vfy.date_taken_settle

                 ) + 1



          when ( vfy.receipt_settle_date is not null and vfy.receipt_settle_date <> '00000000' )

            then dats_days_between(

                   case

                     when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                       then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

                     else vfy.due_date

                   end,

                   vfy.receipt_settle_date

                 ) + 1



          else 1

        end

      )                                                          as RawDaysDiff,



      // -------------------------------------------------------------------------

      // 1. Manual Days Difference = (Settlement Date - Manual Due Date) + 1

      // -------------------------------------------------------------------------

      max(

        case

          when (

            case

              when vfy.manual_due_days is not null and vfy.manual_due_days <> 0

                then dats_add_days(

                       case

                         when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                           then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

                         else vfy.due_date

                       end,

                       vfy.manual_due_days,

                       'NULL'

                     )

              when vfy.manual_due_date is not null and vfy.manual_due_date <> '00000000'

                then vfy.manual_due_date

              else (

                case

                  when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                    then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

                  else vfy.due_date

                end

              )

            end

          ) is null

          or (

            case

              when vfy.manual_due_days is not null and vfy.manual_due_days <> 0

                then dats_add_days(

                       case

                         when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                           then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

                         else vfy.due_date

                       end,

                       vfy.manual_due_days,

                       'NULL'

                     )

              when vfy.manual_due_date is not null and vfy.manual_due_date <> '00000000'

                then vfy.manual_due_date

              else (

                case

                  when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                    then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

                  else vfy.due_date

                end

              )

            end

          ) = '00000000'

            then 0



          when ( vfy.date_taken_settle is not null and vfy.date_taken_settle <> '00000000' )

            then dats_days_between(

                   case

                     when vfy.manual_due_days is not null and vfy.manual_due_days <> 0

                       then dats_add_days(

                              case

                                when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                                  then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

                                else vfy.due_date

                              end,

                              vfy.manual_due_days,

                              'NULL'

                            )

                     when vfy.manual_due_date is not null and vfy.manual_due_date <> '00000000'

                       then vfy.manual_due_date

                     else (

                       case

                         when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                           then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

                         else vfy.due_date

                       end

                     )

                   end,

                   vfy.date_taken_settle

                 ) + 1



          when ( vfy.receipt_settle_date is not null and vfy.receipt_settle_date <> '00000000' )

            then dats_days_between(

                   case

                     when vfy.manual_due_days is not null and vfy.manual_due_days <> 0

                       then dats_add_days(

                              case

                                when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                                  then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

                                else vfy.due_date

                              end,

                              vfy.manual_due_days,

                              'NULL'

                            )

                     when vfy.manual_due_date is not null and vfy.manual_due_date <> '00000000'

                       then vfy.manual_due_date

                     else (

                       case

                         when vfy.inv_date is not null and vfy.inv_date <> '00000000' and bp.DueDays > 0

                           then dats_add_days( vfy.inv_date, bp.DueDays, 'NULL' )

                         else vfy.due_date

                       end

                     )

                   end,

                   vfy.receipt_settle_date

                 ) + 1



          else 1

        end

      )                                                          as ManualDaysDiff

}

group by

  vfy.company_code,

  vfy.clear_fiscal_year,

  vfy.clearing_document,

  vfy.line_fiscal_year,

  vfy.line_document,

  vfy.line_item,

  vfy.company_code_curr

