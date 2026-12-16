-- Gold: one row per invoice (order, cancellation or adjustment), with the
-- amounts split into product value and other charges such as postage.

with lines as (

    select * from {{ ref('slv_invoice_lines') }}

)

select
    invoice,
    case
        when invoice like 'A%' then 'bad_debt_adjustment'
        when invoice like 'C%' then 'cancellation'
        else 'order'
    end                                                                           as invoice_type,
    max(customer_id)                                                              as customer_id,
    max(country)                                                                  as country,
    min(invoiced_at)                                                              as invoiced_at,
    cast(min(invoiced_at) as date)                                                as invoice_date,
    count(*)                                                                      as line_count,
    sum(case when stock_category = 'product' then quantity else 0 end)            as product_units,
    sum(case when stock_category = 'product' then line_amount else 0 end)         as product_amount,
    sum(case when stock_category <> 'product' then line_amount else 0 end)        as other_charges,
    sum(line_amount)                                                              as total_amount
from lines
group by invoice
