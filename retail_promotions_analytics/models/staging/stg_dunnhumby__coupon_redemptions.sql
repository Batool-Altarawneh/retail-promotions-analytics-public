WITH source AS (

    SELECT *
    FROM {{ source('bronze', 'coupon_redempt') }}

),

renamed AS (

    SELECT
        household_key,
        DAY AS day_number,
        COUPON_UPC AS coupon_upc,
        CAMPAIGN AS campaign
    FROM source

)

SELECT *
FROM renamed