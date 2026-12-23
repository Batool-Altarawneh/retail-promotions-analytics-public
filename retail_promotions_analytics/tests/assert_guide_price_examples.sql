with guide_rows as (

    select *
    from {{ ref('int_transactions_priced') }}

    where product_id = 819063
        and (
            (household_key = 2381 and day_number = 534)
            or
            (household_key = 1431 and day_number = 671)
            or
            (household_key = 888 and day_number = 540)
        )

),

validation as (

    select
        count(*) as row_count,

        count(
            case when round(shelf_price_per_unit, 2) = 1.67
                then 1
            end
        ) as correct_shelf_price_count,

        count(
            case when household_key = 2381
                and customer_paid = 1.67
                and loyalty_price_per_unit = 1.67
                then 1
            end
        ) as correct_household_2381_count,

        count(
            case when household_key = 1431
                and customer_paid = 2.00
                and loyalty_price_per_unit = 1.00
                then 1
            end
        ) as correct_household_1431_count,

        count(
            case when household_key = 888
                and customer_paid = 2.34
                and loyalty_price_per_unit = 1.67
                then 1
            end
        ) as correct_household_888_count

    from guide_rows

)

select *
from validation
where row_count != 3
    or correct_shelf_price_count != 3
    or correct_household_2381_count != 1
    or correct_household_1431_count != 1
    or correct_household_888_count != 1