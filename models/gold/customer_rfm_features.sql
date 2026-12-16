-- Gold: recency, frequency and monetary features per identified customer,
-- measured as of the day after the last invoice in the data. This is the
-- input for customer segmentation.

with snapshot as (

    select cast(max(invoice_date) as date) as last_invoice_date
    from {{ ref('fct_sales') }}

)

select
    c.customer_id,
    c.country,
    {{ dbt.datediff('c.last_order_date', 's.last_invoice_date', 'day') }} + 1   as recency_days,
    c.lifetime_orders                                                          as frequency,
    c.lifetime_net_revenue                                                     as monetary,
    {{ dbt.datediff('c.first_order_date', 's.last_invoice_date', 'day') }} + 1  as tenure_days,
    c.lifetime_refunds / nullif(c.lifetime_gross_revenue, 0)                   as refund_share
from {{ ref('dim_customer') }} as c
cross join snapshot as s
where c.lifetime_orders > 0
