-- Bronze: a faithful, untyped copy of the source with one lineage column.
-- No rows are dropped or changed here; every cleaning decision happens in Silver.

select
    invoice,
    stock_code,
    description,
    quantity,
    invoice_date,
    price,
    customer_id,
    country,
    source_sheet,
    {{ dbt.current_timestamp() }} as _loaded_at
from {{ source('raw', 'online_retail_ii') }}
