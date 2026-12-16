-- Reconciliation: each month's net revenue in agg_monthly_kpis must equal the
-- sum of that month's days in agg_daily_revenue.

with daily_by_month as (

    select
        cast({{ dbt.date_trunc('month', 'invoice_date') }} as date) as month_start,
        sum(net_revenue) as net_revenue
    from {{ ref('agg_daily_revenue') }}
    group by 1

)

select
    m.month_start,
    m.net_revenue as monthly_net_revenue,
    d.net_revenue as daily_net_revenue
from {{ ref('agg_monthly_kpis') }} as m
full outer join daily_by_month as d
    on m.month_start = d.month_start
where m.month_start is null
   or d.month_start is null
   or abs(m.net_revenue - d.net_revenue) > 0.005
