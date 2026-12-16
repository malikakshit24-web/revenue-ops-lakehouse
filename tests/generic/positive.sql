{% test positive(model, column_name) %}

-- Fails for every row where the column is zero, negative or null.
select *
from {{ model }}
where not ({{ column_name }} > 0)
   or {{ column_name }} is null

{% endtest %}
