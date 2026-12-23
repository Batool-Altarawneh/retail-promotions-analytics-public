WITH source AS (

    SELECT *
    FROM {{ source('bronze', 'product') }}

),

renamed AS (

    SELECT
        PRODUCT_ID AS product_id,
        MANUFACTURER AS manufacturer,
        DEPARTMENT AS department,
        BRAND AS brand,
        COMMODITY_DESC AS commodity_desc,
        SUB_COMMODITY_DESC AS sub_commodity_desc,
        CURR_SIZE_OF_PRODUCT AS curr_size_of_product
    FROM source

)

SELECT *
FROM renamed