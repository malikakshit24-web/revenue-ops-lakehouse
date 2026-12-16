-- Gold: daily revenue by country. This is the table a Power BI report or a
-- forecast reads, so its totals are tested against the fact tables.

with movements as (

    select
        invoice_date,
        country,
        invoice,
        customer_id,
        revenue                   as gross_sales,
        cast(0 as decimal(18, 2)) as refunds,
        quantity                  as units_sold,
        0                         as units_returned
    from {{ ref('fct_sales') }}

    union all

    select
        invoice_date,
        country,
        cast(null as {{ dbt.type_string() }}) as invoice,
        cast(null as {{ dbt.type_string() }}) as customer_id,
        cast(0 as decimal(18, 2))             as gross_sales,
        refund_amount                         as refunds,
        0                                     as units_sold,
        units_returned
    from {{ ref('fct_returns') }}

)

select
    invoice_date,
    country,
    sum(gross_sales)                  as gross_sales,
    sum(refunds)                      as refunds,
    sum(gross_sales) - sum(refunds)   as net_revenue,
    sum(units_sold)                   as units_sold,
    sum(units_returned)               as units_returned,
    count(distinct invoice)           as orders,
    count(distinct customer_id)       as customers
from movements
group by invoice_date, country
