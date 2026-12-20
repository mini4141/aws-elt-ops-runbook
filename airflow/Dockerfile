FROM apache/airflow:2.10.5-python3.12
USER airflow
COPY requirements.txt dbt-requirements.txt /tmp/
RUN pip install --no-cache-dir -r /tmp/requirements.txt \
 && python -m venv /home/airflow/dbt-venv \
 && /home/airflow/dbt-venv/bin/pip install --no-cache-dir -r /tmp/dbt-requirements.txt
ENV DBT_PROFILES_DIR=/opt/airflow/dbt \
    DBT_PROJECT_DIR=/opt/airflow/dbt \
    PYTHONPATH=/opt/airflow/plugins
