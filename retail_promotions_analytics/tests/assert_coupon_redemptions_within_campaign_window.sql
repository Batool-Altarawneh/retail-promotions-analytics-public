-- Detect coupon redemptions occurring outside
-- the corresponding campaign's inclusive date window.

select
    r.household_key,
    r.campaign,
    r.coupon_upc,
    r.day_number,
    c.start_day,
    c.end_day

from {{ ref('stg_dunnhumby__coupon_redemptions') }} as r

inner join {{ ref('stg_dunnhumby__campaigns') }} as c
    on r.campaign = c.campaign

where
    r.day_number < c.start_day
    or r.day_number > c.end_day