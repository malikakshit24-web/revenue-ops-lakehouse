-- Gold: products and non-product charges (postage, fees, vouchers, ...).
-- Filter on is_product to get the sellable catalogue.

select
    stock_code,
    description,
    stock_category,
    is_product,
    first_sold_on,
    last_sold_on,
    units_sold
from {{ ref('slv_products') }}
