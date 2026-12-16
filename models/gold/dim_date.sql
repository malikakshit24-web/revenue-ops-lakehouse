-- Gold: one row per calendar day, including days with no trading,
-- so time series built on this table have no silent gaps.

with days as (

    {{ dbt.date_spine(
        datepart="day",
        start_date="cast('" ~ var('calendar_start') ~ "' as date)",
        end_date="cast('" ~ var('calendar_end') ~ "' as date)"
    ) }}

),

spine as (

    select cast(date_day as date) as date_day
    from days

)

select
    date_day,
    extract(year from date_day)                                        as year,
    extract(quarter from date_day)                                     as quarter,
    extract(month from date_day)                                       as month,
    cast({{ dbt.date_trunc('month', 'date_day') }} as date)            as month_start,
    cast({{ dbt.date_trunc('week', 'date_day') }} as date)             as week_start,
    {{ dbt.datediff(dbt.date_trunc('week', 'date_day'), 'date_day', 'day') }} + 1
                                                                       as day_of_week,
    {{ dbt.datediff(dbt.date_trunc('week', 'date_day'), 'date_day', 'day') }} >= 5
                                                                       as is_weekend
from spine
