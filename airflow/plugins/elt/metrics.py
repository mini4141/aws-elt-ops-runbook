"""Custom StatsD metrics. The statsd exporter maps them to Prometheus (observability/statsd-mapping.yml)."""
from __future__ import annotations

from airflow.stats import Stats


def gauge(name: str, value: float) -> None:
    Stats.gauge(f"elt.{name}", value)


def task_failed(context) -> None:
    """on_failure_callback: raises the elt_task_failed gauge for this task."""
    gauge(f"task_failed.{context['task_instance'].task_id}", 1)


def task_ok(context) -> None:
    """on_success_callback: clears the gauge, which resolves the alert."""
    gauge(f"task_failed.{context['task_instance'].task_id}", 0)
