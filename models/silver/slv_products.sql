-- Silver: one row per stock code. The same code is often typed with slightly
-- different descriptions, so the description used most often on sales wins.

with lines as (

    select * from {{ ref('slv_invoice_lines') }}

),

description_counts as (

    select
        stock_code,
        description,
        count(*) as times_used
    from lines
    where description is not null
      and line_type = 'sale'
    group by stock_code, description

),

ranked_descriptions as (

    select
        stock_code,
        description,
        row_number() over (
            partition by stock_code
            order by times_used desc, description
        ) as rank_in_code
    from description_counts

),

stats as (

    select
        stock_code,
        max(stock_category)                                           as stock_category,
        min(case when line_type = 'sale' then invoice_date end)       as first_sold_on,
        max(case when line_type = 'sale' then invoice_date end)       as last_sold_on,
        sum(case when line_type = 'sale' then quantity else 0 end)    as units_sold,
        count(distinct description)                                   as description_variants
    from lines
    group by stock_code

)

select
    s.stock_code,
    coalesce(d.description, 'UNKNOWN')   as description,
    s.stock_category,
    s.stock_category = 'product'         as is_product,
    s.first_sold_on,
    s.last_sold_on,
    s.units_sold,
    s.description_variants
from stats as s
left join ranked_descriptions as d
    on s.stock_code = d.stock_code
   and d.rank_in_code = 1
