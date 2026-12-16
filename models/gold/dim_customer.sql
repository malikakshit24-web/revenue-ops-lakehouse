-- Gold: identified customers with lifetime value. Net revenue is product sales
-- minus product refunds.

with sales as (

    select
        customer_id,
        count(distinct invoice)   as orders,
        sum(revenue)              as gross_revenue,
        min(invoice_date)         as first_order_date,
        max(invoice_date)         as last_order_date
    from {{ ref('fct_sales') }}
    where customer_id is not null
    group by customer_id

),

refunds as (

    select
        customer_id,
        sum(refund_amount) as refunded
    from {{ ref('fct_returns') }}
    where customer_id is not null
    group by customer_id

)

select
    c.customer_id,
    c.country,
    s.first_order_date,
    s.last_order_date,
    cast({{ dbt.date_trunc('month', 's.first_order_date') }} as date)   as cohort_month,
    coalesce(s.orders, 0)                                               as lifetime_orders,
    coalesce(s.gross_revenue, 0)                                        as lifetime_gross_revenue,
    coalesce(r.refunded, 0)                                             as lifetime_refunds,
    coalesce(s.gross_revenue, 0) - coalesce(r.refunded, 0)              as lifetime_net_revenue
from {{ ref('slv_customers') }} as c
left join sales as s
    on c.customer_id = s.customer_id
left join refunds as r
    on c.customer_id = r.customer_id
