-- Gold: one row per cancelled product line. Quantities and amounts are flipped
-- to positive numbers, so "units returned" and "refund amount" read naturally.

select
    line_id,
    invoice,
    invoice_date,
    invoiced_at,
    stock_code,
    customer_id,
    country,
    -quantity     as units_returned,
    unit_price,
    -line_amount  as refund_amount
from {{ ref('slv_invoice_lines') }}
where line_type = 'cancellation'
  and stock_category = 'product'
  and quantity < 0
