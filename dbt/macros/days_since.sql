{#- The only adapter-specific SQL in the project: age of a timestamp in days. -#}
{% macro days_since(expr) %}
    {{ return(adapter.dispatch('days_since', 'orders_elt')(expr)) }}
{% endmacro %}

{% macro default__days_since(expr) %}
    cast(extract(epoch from (now() - {{ expr }})) / 86400 as decimal(10, 2))
{% endmacro %}

{% macro redshift__days_since(expr) %}
    datediff(hour, {{ expr }}, getdate()) / 24.0
{% endmacro %}
