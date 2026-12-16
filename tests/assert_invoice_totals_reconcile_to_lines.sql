-- Reconciliation: invoice totals in fct_invoices must add up to the Silver
-- lines they summarise, so no line is dropped when rolling up to invoices.

with invoices as (

    select sum(total_amount) as total_amount
    from {{ ref('fct_invoices') }}

),

lines as (

    select sum(line_amount) as total_amount
    from {{ ref('slv_invoice_lines') }}

)

select
    invoices.total_amount as invoice_total,
    lines.total_amount    as line_total
from invoices
cross join lines
where abs(invoices.total_amount - lines.total_amount) > 0.005
