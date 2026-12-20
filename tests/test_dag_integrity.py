"""DAG import and structure."""
from airflow.models import DagBag


def test_dag_imports_without_errors():
    bag = DagBag(dag_folder="/opt/airflow/dags", include_examples=False)
    assert not bag.import_errors, bag.import_errors


def test_dag_structure():
    dag = DagBag(dag_folder="/opt/airflow/dags", include_examples=False).get_dag("orders_elt")
    assert dag is not None
    assert dag.schedule_interval == "@hourly"
    ids = set(dag.task_ids)
    assert {"check_schema", "extract_orders", "load_orders", "reconcile", "dbt_run", "dbt_test", "dbt_freshness"} <= ids
    assert dag.get_task("check_schema").retries == 0
    assert {t.task_id for t in dag.get_task("check_schema").downstream_list} == {"extract_orders", "extract_customers"}
