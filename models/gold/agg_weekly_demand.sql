-- Gold: weekly units and revenue per product, the input for demand forecasting.
-- Weeks start on Monday. Only weeks with sales appear; a forecasting job fills
-- the zero weeks from dim_date.

select
    cast({{ dbt.date_trunc('week', 'invoice_date') }} as date)  as week_start,
    stock_code,
    sum(quantity)                                               as units_sold,
    sum(revenue)                                                as gross_sales,
    count(distinct invoice)                                     as orders
from {{ ref('fct_sales') }}
group by 1, 2
