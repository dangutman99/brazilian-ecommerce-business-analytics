"""Funciones reutilizables para la auditoría de calidad de datos (Data Quality Assessment).

Ninguna función modifica los DataFrames recibidos: todas devuelven objetos nuevos.
"""

import hashlib
from pathlib import Path

import numpy as np
import pandas as pd

DEFAULT_DATETIME_FORMAT = "%Y-%m-%d %H:%M:%S"


def to_pct(count: int | float, total: int | float, decimals: int = 2) -> float:
    """Calcula un porcentaje redondeado, devolviendo NaN si el total es cero."""
    return np.round(count / total * 100, decimals) if total else np.nan


# ---------------------------------------------------------------------------
# Completeness
# ---------------------------------------------------------------------------
def build_missing_values_report(df: pd.DataFrame) -> pd.DataFrame:
    """Devuelve, por columna, el número y porcentaje de nulos y el número de no nulos."""
    null_count = df.isna().sum()
    return pd.DataFrame(
        {
            "null_count": null_count,
            "null_pct": np.round(null_count / len(df) * 100, 2),
            "non_null_count": df.notna().sum(),
        }
    )


def build_completeness_report(datasets: dict[str, pd.DataFrame]) -> pd.DataFrame:
    """Une los informes de nulos de varios datasets en una tabla con índice (dataset, column)."""
    return pd.concat(
        {name: build_missing_values_report(df) for name, df in datasets.items()},
        names=["dataset", "column"],
    )


# ---------------------------------------------------------------------------
# Uniqueness
# ---------------------------------------------------------------------------
def check_key_uniqueness(df: pd.DataFrame, key_columns: list[str]) -> dict:
    """Comprueba si una combinación de columnas identifica de forma única cada fila."""
    duplicated_keys = int(df.duplicated(subset=key_columns).sum())
    return {
        "key_columns": ", ".join(key_columns),
        "rows": len(df),
        "distinct_keys": len(df) - duplicated_keys,
        "duplicated_keys": duplicated_keys,
        "duplicated_pct": to_pct(duplicated_keys, len(df)),
        "is_unique": duplicated_keys == 0,
    }


# ---------------------------------------------------------------------------
# Referential Integrity
# ---------------------------------------------------------------------------
def check_referential_integrity(
    child_df: pd.DataFrame,
    child_key: str,
    parent_df: pd.DataFrame,
    parent_key: str,
) -> dict:
    """Evalúa una relación padre-hijo: huérfanos, padres sin hijos, unicidad y cardinalidad."""
    child_values = child_df[child_key]
    parent_values = parent_df[parent_key]
    orphan_rows = int((~child_values.isin(parent_values)).sum())
    parents_without_child = int((~parent_values.isin(child_values)).sum())
    children_per_parent = child_values.value_counts()

    return {
        "parent_key_unique": parent_values.is_unique,
        "child_rows": len(child_df),
        "orphan_child_rows": orphan_rows,
        "orphan_pct": to_pct(orphan_rows, len(child_df)),
        "parent_rows": len(parent_df),
        "parents_without_child": parents_without_child,
        "parents_without_child_pct": to_pct(parents_without_child, len(parent_df)),
        "parents_with_many_children": int((children_per_parent > 1).sum()),
        "max_children_per_parent": int(children_per_parent.max()),
    }


# ---------------------------------------------------------------------------
# Validity y Temporal Consistency
# ---------------------------------------------------------------------------
def parse_datetime_columns(
    df: pd.DataFrame,
    columns: list[str],
    datetime_format: str = DEFAULT_DATETIME_FORMAT,
) -> pd.DataFrame:
    """Devuelve una COPIA con las columnas indicadas convertidas a datetime (conversión temporal).

    Los valores que no cumplen el formato se convierten en NaT para poder contarlos.
    """
    parsed_df = df.copy()
    for column in columns:
        parsed_df[column] = pd.to_datetime(parsed_df[column], format=datetime_format, errors="coerce")
    return parsed_df


def build_rule_report(rules: dict[str, pd.Series]) -> pd.DataFrame:
    """Cuantifica cuántos registros cumplen cada condición de una lista de comprobaciones.

    Cada regla es una máscara booleana (True = registro afectado). El porcentaje se
    calcula sobre la longitud de la propia máscara, es decir, sobre su población base.
    """
    report = pd.DataFrame(
        [
            {
                "rule": rule,
                "base_records": len(mask),
                "affected_records": int(mask.sum()),
                "affected_pct": to_pct(mask.sum(), len(mask)),
            }
            for rule, mask in rules.items()
        ]
    )
    return report.set_index("rule")


# ---------------------------------------------------------------------------
# Control de no modificación
# ---------------------------------------------------------------------------
def compute_fingerprint(df: pd.DataFrame) -> int:
    """Calcula una huella (hash) del contenido para verificar que un DataFrame no ha cambiado."""
    return int(pd.util.hash_pandas_object(df, index=True).sum())


def compute_file_checksums(directory: Path, pattern: str = "*.csv") -> dict[str, str]:
    """Calcula el SHA-256 de cada archivo para verificar que los ficheros en disco no cambian."""
    return {
        file_path.name: hashlib.sha256(file_path.read_bytes()).hexdigest()
        for file_path in sorted(directory.glob(pattern))
    }
