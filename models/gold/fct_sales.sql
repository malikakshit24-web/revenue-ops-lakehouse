-- Gold: one row per product sale line. Revenue here is gross: cancellations
-- live in fct_returns, and postage, fees and adjustments are excluded.

select
    line_id,
    invoice,
    invoice_date,
    invoiced_at,
    stock_code,
    customer_id,
    country,
    quantity,
    unit_price,
    line_amount as revenue
from {{ ref('slv_invoice_lines') }}
where line_type = 'sale'
  and stock_category = 'product'
