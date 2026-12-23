WITH source AS (

    SELECT *
    FROM {{ source('bronze', 'transaction_data') }}

),

renamed AS (

    SELECT
        household_key,
        BASKET_ID AS basket_id,
        DAY AS day_number,
        PRODUCT_ID AS product_id,
        QUANTITY AS quantity,
        SALES_VALUE AS sales_value,
        STORE_ID AS store_id,
        RETAIL_DISC AS retail_disc,
        CASE
            WHEN LENGTH(TRANS_TIME) BETWEEN 1 AND 3
                THEN LPAD(TRANS_TIME, 4, '0')
            ELSE TRANS_TIME
        END AS trans_time,
        WEEK_NO AS week_no,
        COUPON_DISC AS coupon_disc,
        COUPON_MATCH_DISC AS coupon_match_disc

    FROM source

)

SELECT *
FROM renamed