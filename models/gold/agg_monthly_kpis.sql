-- Gold: the monthly KPI set (revenue, orders, average order value, active and
-- new customers, return rate). One row per calendar month.

with sales as (

    select
        cast({{ dbt.date_trunc('month', 'invoice_date') }} as date) as month_start,
        invoice,
        customer_id,
        revenue
    from {{ ref('fct_sales') }}

),

monthly_sales as (

    select
        month_start,
        sum(revenue)                 as gross_sales,
        count(distinct invoice)      as orders,
        count(distinct customer_id)  as active_customers
    from sales
    group by month_start

),

monthly_refunds as (

    select
        cast({{ dbt.date_trunc('month', 'invoice_date') }} as date) as month_start,
        sum(refund_amount) as refunds
    from {{ ref('fct_returns') }}
    group by 1

),

new_customers as (

    select
        cohort_month as month_start,
        count(*)     as new_customers
    from {{ ref('dim_customer') }}
    where cohort_month is not null
    group by cohort_month

)

select
    s.month_start,
    s.gross_sales,
    coalesce(r.refunds, 0)                                         as refunds,
    s.gross_sales - coalesce(r.refunds, 0)                         as net_revenue,
    s.orders,
    cast(s.gross_sales / nullif(s.orders, 0) as decimal(18, 2))    as average_order_value,
    s.active_customers,
    coalesce(n.new_customers, 0)                                   as new_customers,
    cast(coalesce(r.refunds, 0) / nullif(s.gross_sales, 0) as decimal(9, 4))
                                                                   as return_rate
from monthly_sales as s
left join monthly_refunds as r
    on s.month_start = r.month_start
left join new_customers as n
    on s.month_start = n.month_start
