-- Silver: one row per real invoice line, typed, cleaned and classified.
--
-- Cleaning decisions (each one is tested):
--   1. Sheet overlap: rows from the 2009-2010 sheet dated on or after
--      var('sheet_overlap_start') are dropped. The 2010-2011 sheet holds the
--      same rows (22,523 in the full data).
--   2. Exact duplicates: rows identical in every column are kept once.
--   3. Stock codes are trimmed and upper-cased ('84797b' and '84797B' are one product).
--   4. Each line gets a line_type, so Gold can choose what counts as revenue.

with bronze as (

    select * from {{ ref('brz_online_retail') }}

),

typed as (

    select
        trim(invoice)                                        as invoice,
        upper(trim(stock_code))                              as stock_code,
        nullif(trim(description), '')                        as description,
        cast(quantity as integer)                            as quantity,
        cast(invoice_date as timestamp)                      as invoiced_at,
        cast(price as decimal(18, 3))                        as unit_price,
        nullif(trim(customer_id), '')                        as customer_id,
        trim(country)                                        as country,
        source_sheet
    from bronze
    where not (
        source_sheet = 'Year 2009-2010'
        and cast(invoice_date as timestamp) >= cast('{{ var("sheet_overlap_start") }}' as timestamp)
    )

),

deduplicated as (

    select
        *,
        row_number() over (
            partition by invoice, stock_code, description, quantity,
                         invoiced_at, unit_price, customer_id, country
            order by source_sheet
        ) as occurrence
    from typed

),

non_product as (

    select upper(stock_code) as stock_code, category
    from {{ ref('non_product_stock_codes') }}

)

select
    {{ dbt.hash(dbt.concat([
        "d.invoice", "'|'",
        "d.stock_code", "'|'",
        "coalesce(d.description, '')", "'|'",
        "cast(d.quantity as " ~ dbt.type_string() ~ ")", "'|'",
        "cast(d.invoiced_at as " ~ dbt.type_string() ~ ")", "'|'",
        "cast(d.unit_price as " ~ dbt.type_string() ~ ")", "'|'",
        "coalesce(d.customer_id, '')", "'|'",
        "d.country"
    ])) }}                                                   as line_id,
    d.invoice,
    d.stock_code,
    d.description,
    d.quantity,
    d.invoiced_at,
    cast(d.invoiced_at as date)                              as invoice_date,
    d.unit_price,
    cast(d.quantity * d.unit_price as decimal(18, 2))        as line_amount,
    d.customer_id,
    d.customer_id is null                                    as is_guest,
    d.country,
    d.source_sheet,
    case
        when np.stock_code is not null then np.category
        when d.stock_code like 'GIFT%' then 'voucher'
        else 'product'
    end                                                      as stock_category,
    case
        when d.invoice like 'A%'                              then 'bad_debt_adjustment'
        when d.invoice like 'C%'                              then 'cancellation'
        when np.stock_code is not null
          or d.stock_code like 'GIFT%'                        then 'non_product_charge'
        when d.quantity > 0 and d.unit_price > 0              then 'sale'
        else 'stock_adjustment'
    end                                                      as line_type
from deduplicated as d
left join non_product as np
    on d.stock_code = np.stock_code
where d.occurrence = 1
