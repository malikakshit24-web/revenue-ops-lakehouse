-- Reconciliation: Silver must hold exactly one row for every distinct Bronze
-- row outside the sheet overlap. A different count means rows were lost or
-- duplicated during cleaning. Returns a row (fails) when the counts differ.

with expected as (

    select count(*) as row_count
    from (
        select distinct
            trim(invoice),
            upper(trim(stock_code)),
            nullif(trim(description), ''),
            cast(quantity as integer),
            cast(invoice_date as timestamp),
            cast(price as decimal(18, 3)),
            nullif(trim(customer_id), ''),
            trim(country)
        from {{ ref('brz_online_retail') }}
        where not (
            source_sheet = 'Year 2009-2010'
            and cast(invoice_date as timestamp) >= cast('{{ var("sheet_overlap_start") }}' as timestamp)
        )
    ) as distinct_rows

),

actual as (

    select count(*) as row_count
    from {{ ref('slv_invoice_lines') }}

)

select
    expected.row_count as expected_rows,
    actual.row_count   as actual_rows
from expected
cross join actual
where expected.row_count <> actual.row_count
