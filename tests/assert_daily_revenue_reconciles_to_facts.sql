-- Reconciliation: total gross sales and refunds in agg_daily_revenue must equal
-- the totals of the fact tables they come from, to the penny.

with daily as (

    select sum(gross_sales) as gross_sales, sum(refunds) as refunds
    from {{ ref('agg_daily_revenue') }}

),

facts as (

    select
        (select sum(revenue) from {{ ref('fct_sales') }})          as gross_sales,
        (select sum(refund_amount) from {{ ref('fct_returns') }})  as refunds

)

select
    daily.gross_sales as daily_gross_sales,
    facts.gross_sales as fact_gross_sales,
    daily.refunds     as daily_refunds,
    facts.refunds     as fact_refunds
from daily
cross join facts
where abs(daily.gross_sales - facts.gross_sales) > 0.005
   or abs(daily.refunds - facts.refunds) > 0.005
