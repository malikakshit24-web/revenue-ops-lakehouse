{#
    Use the layer name (bronze / silver / gold) as the schema itself, instead of
    dbt's default "<target schema>_<layer>". On DuckDB this gives bronze.*, silver.*
    and gold.*; on Databricks the same three schemas inside the target catalog.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
