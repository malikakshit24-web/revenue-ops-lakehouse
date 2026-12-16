-- The 2009-2010 sheet repeats the first days of the 2010-2011 sheet.
-- None of those repeated rows may reach Silver.

select *
from {{ ref('slv_invoice_lines') }}
where source_sheet = 'Year 2009-2010'
  and invoiced_at >= cast('{{ var("sheet_overlap_start") }}' as timestamp)
