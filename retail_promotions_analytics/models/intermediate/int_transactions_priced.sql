with transactions as (

    select *
    from {{ ref('stg_dunnhumby__transactions') }}

)

select
    *,

    -- Pricing calculations
    sales_value + coupon_disc as customer_paid,

    sales_value - retail_disc - coupon_match_disc
        as shelf_total,

    (sales_value - retail_disc - coupon_match_disc)
        / nullif(quantity, 0) as shelf_price_per_unit,

    (sales_value - coupon_match_disc)
        / nullif(quantity, 0) as loyalty_price_per_unit,

    -- Discount amounts
    -1 * retail_disc as loyalty_discount_amount,

    -1 * coupon_match_disc as coupon_match_amount,

    -1 * coupon_disc as manufacturer_coupon_amount,

    -- Discount flags
    retail_disc < 0 as has_loyalty_discount,

    coupon_disc < 0 as has_coupon,

    coupon_match_disc < 0 as has_coupon_match,

    (
        retail_disc < 0
        or coupon_disc < 0
        or coupon_match_disc < 0
    ) as is_on_discount

from transactions