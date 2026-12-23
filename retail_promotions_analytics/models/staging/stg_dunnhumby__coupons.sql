WITH source AS (

    SELECT *
    FROM {{ source('bronze', 'coupon') }}

),

renamed AS (

    SELECT DISTINCT
        COUPON_UPC AS coupon_upc,
        PRODUCT_ID AS product_id,
        CAMPAIGN AS campaign
    FROM source

)

SELECT *
FROM renamed