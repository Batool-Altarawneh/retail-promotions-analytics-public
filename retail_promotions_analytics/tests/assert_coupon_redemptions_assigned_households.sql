-- Detect coupon redemptions from households that were
-- not assigned to the corresponding campaign.

select
    r.household_key,
    r.campaign,
    r.coupon_upc,
    r.day_number

from {{ ref('stg_dunnhumby__coupon_redemptions') }} as r

left anti join
    {{ ref('stg_dunnhumby__household_campaigns') }} as hc

    on r.household_key = hc.household_key
    and r.campaign = hc.campaign