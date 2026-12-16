-- Silver: one row per identified customer. Guest lines (no customer_id) are
-- excluded. A few customers bought from more than one country; the country
-- they ordered from most often is used.

with lines as (

    select * from {{ ref('slv_invoice_lines') }}
    where customer_id is not null

),

country_counts as (

    select
        customer_id,
        country,
        count(distinct invoice) as invoices
    from lines
    group by customer_id, country

),

ranked_countries as (

    select
        customer_id,
        country,
        row_number() over (
            partition by customer_id
            order by invoices desc, country
        ) as rank_in_customer
    from country_counts

),

activity as (

    select
        customer_id,
        min(invoiced_at)                as first_seen_at,
        max(invoiced_at)                as last_seen_at,
        count(distinct country)         as countries_used
    from lines
    group by customer_id

)

select
    a.customer_id,
    c.country,
    a.first_seen_at,
    a.last_seen_at,
    a.countries_used
from activity as a
inner join ranked_countries as c
    on a.customer_id = c.customer_id
   and c.rank_in_customer = 1
