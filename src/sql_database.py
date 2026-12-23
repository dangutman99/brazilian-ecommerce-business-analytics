"""Construcción, consulta y exportación de la base de datos analítica SQLite (Fase 5).

Los archivos .sql de la carpeta sql/ son la fuente de verdad de toda la lógica analítica.
Este módulo solo:
- comprueba el entorno de SQLite;
- ejecuta los scripts en el orden de construcción;
- carga la capa de staging desde los CSV procesados (con sus tipos restaurados);
- ejecuta consultas con nombre y devuelve DataFrames;
- exporta las fuentes de Power BI a CSV;
- ofrece utilidades para comparar resultados de SQL con los de Python.

No añade dependencias: usa sqlite3, csv, math y time de la biblioteca estándar.
"""

import csv
import math
import re
import sqlite3
import time
from pathlib import Path

import numpy as np
import pandas as pd

from src.data_loading import PROCESSED_DATA_SUBDIR, PROCESSED_DATETIME_FORMAT, load_processed_datasets

ANALYTICS_SUBDIR = Path("data") / "analytics"
DATABASE_FILENAME = "olist_analytics.db"
EXPORTS_SUBDIR = ANALYTICS_SUBDIR / "exports"
SQL_SUBDIR = Path("sql")
STAGING_PREFIX = "stg_"

# Versión mínima de SQLite: tablas STRICT (3.37) y ORDER BY dentro de group_concat (3.44)
MIN_SQLITE_VERSION = (3, 44, 0)

# Funciones matemáticas que usan el intervalo de Wilson y la distancia Haversine. Si la
# compilación de SQLite no las incluye, se registran desde el módulo estándar math.
MATH_FUNCTIONS = {"sqrt": math.sqrt, "sin": math.sin, "cos": math.cos, "asin": math.asin, "radians": math.radians}

# Orden de construcción (sql/). Los scripts de análisis y de validación no crean objetos.
SETUP_CHECKS_FILE = "00_setup/00_checks.sql"
DROP_OBJECTS_FILE = "00_setup/01_drop_objects.sql"
STAGING_DDL_FILE = "01_staging/01_create_staging.sql"
CORE_FILES = (
    "02_core/01_dim_date.sql",
    "02_core/02_dim_customer.sql",
    "02_core/03_dim_customer_person.sql",
    "02_core/04_dim_seller.sql",
    "02_core/05_dim_product.sql",
    "02_core/06_dim_geolocation.sql",
    "02_core/07_fact_orders.sql",
    "02_core/08_fact_order_items.sql",
    "02_core/09_fact_payments.sql",
    "02_core/10_fact_reviews.sql",
    "02_core/11_indexes.sql",
)
BASE_VIEW_FILES = (
    "03_marts/01_vw_items_by_order.sql",
    "03_marts/02_vw_payments_by_order.sql",
    "03_marts/03_vw_order_summary.sql",
    "03_marts/04_vw_customer_summary.sql",
)
MART_FILES = (
    "03_marts/05_mart_monthly_kpis.sql",
    "03_marts/06_mart_logistics_populations.sql",
    "03_marts/07_mart_cohort_retention.sql",
    "03_marts/08_mart_category_performance.sql",
    "03_marts/09_mart_seller_performance.sql",
    "03_marts/10_mart_route_logistics.sql",
    "03_marts/11_mart_satisfaction_by_delivery.sql",
)
# Vistas que solo sirven de fuente a una exportación (Fase 6, decisión D1)
EXPORT_VIEW_FILES = ("03_marts/12_vw_fact_orders_export.sql",)
ANALYSIS_FILES = {
    "business_performance": "04_analysis/01_business_performance.sql",
    "customer_analytics": "04_analysis/02_customer_analytics.sql",
    "product_category": "04_analysis/03_product_category.sql",
    "seller_geographic": "04_analysis/04_seller_geographic.sql",
    "payments_logistics": "04_analysis/05_payments_logistics.sql",
    "customer_satisfaction": "04_analysis/06_customer_satisfaction.sql",
}
VALIDATION_FILES = {
    "grain_and_keys": "05_validation/01_grain_and_keys.sql",
    "referential_integrity": "05_validation/02_referential_integrity.sql",
    "population_flags": "05_validation/03_population_flags.sql",
}

# Fuentes para Power BI: clave que fija la granularidad (y el orden de las filas) y
# columnas que no se exportan. dim_customer y dim_geolocation no forman parte del modelo.
# "source" indica la tabla o vista de origen cuando no coincide con el nombre del archivo:
# fact_orders.csv sale de vw_fact_orders_export (fact_orders + atributos de pedido
# validados de vw_order_summary; decisión D1 de la Fase 6).
POWER_BI_EXPORTS = {
    "dim_date": {"key": ("date_key",), "exclude": ()},
    "dim_customer_person": {"key": ("customer_unique_id",), "exclude": ()},
    "dim_seller": {"key": ("seller_id",), "exclude": ()},
    "dim_product": {"key": ("product_id",), "exclude": ()},
    "fact_orders": {"source": "vw_fact_orders_export", "key": ("order_id",), "exclude": ()},
    "fact_order_items": {"key": ("order_id", "order_item_id"), "exclude": ()},
    "fact_payments": {"key": ("order_id", "payment_sequential"), "exclude": ()},
    "fact_reviews": {"key": ("review_id", "order_id"), "exclude": ("review_comment_title", "review_comment_message")},
    "mart_monthly_kpis": {"key": ("year_month",), "exclude": ()},
    "mart_logistics_populations": {"key": ("population_order",), "exclude": ()},
    "mart_cohort_retention": {"key": ("cohort_month", "months_since_first_purchase"), "exclude": ()},
    "mart_category_performance": {"key": ("category_label",), "exclude": ()},
    "mart_seller_performance": {"key": ("seller_id",), "exclude": ()},
    "mart_route_logistics": {"key": ("seller_state", "customer_state"), "exclude": ()},
    "mart_satisfaction_by_delivery": {"key": ("delivery_outcome", "review_timing", "promise_status_at_answer"), "exclude": ()},
}

QUERY_NAME_PATTERN = re.compile(r"^--\s*name:\s*([A-Za-z0-9_]+)\s*$", re.MULTILINE)


# ---------------------------------------------------------------------------
# Conexión y entorno
# ---------------------------------------------------------------------------
def get_database_path(project_root: Path) -> Path:
    """Ruta de la base de datos generada (data/analytics/olist_analytics.db)."""
    return project_root / ANALYTICS_SUBDIR / DATABASE_FILENAME


def ensure_math_functions(conn: sqlite3.Connection) -> dict[str, str]:
    """Comprueba cada función matemática y registra desde math solo las que falten.

    Devuelve {función: 'native' | 'registered'}. El registro vale solo para esta conexión.
    """
    origin = {}
    for name, function in MATH_FUNCTIONS.items():
        try:
            conn.execute(f"SELECT {name}(0.5)").fetchone()
            origin[name] = "native"
        except sqlite3.OperationalError:
            conn.create_function(name, 1, function, deterministic=True)
            origin[name] = "registered"
    return origin


def open_database(database_path: Path, fresh: bool = False) -> sqlite3.Connection:
    """Abre la base de datos con las claves foráneas activadas.

    Con fresh=True elimina antes el archivo para construir desde un estado limpio.
    """
    if sqlite3.sqlite_version_info < MIN_SQLITE_VERSION:
        required = ".".join(map(str, MIN_SQLITE_VERSION))
        raise RuntimeError(f"SQLite {sqlite3.sqlite_version} no es compatible: se necesita la versión {required} o superior")
    database_path.parent.mkdir(parents=True, exist_ok=True)
    if fresh and database_path.exists():
        database_path.unlink()
    conn = sqlite3.connect(database_path)
    conn.execute("PRAGMA foreign_keys = ON")
    ensure_math_functions(conn)
    return conn


def check_environment(conn: sqlite3.Connection, sql_dir: Path) -> pd.DataFrame:
    """Ejecuta las comprobaciones de sql/00_setup/00_checks.sql y devuelve una fila por requisito."""
    queries = load_named_queries(sql_dir / SETUP_CHECKS_FILE)
    version = run_query(conn, queries["sqlite_version"]).iloc[0, 0]
    math_values = run_query(conn, queries["math_functions"]).iloc[0]
    foreign_keys = run_query(conn, queries["foreign_keys"]).iloc[0, 0]
    origin = ensure_math_functions(conn)
    expected_math = {"sqrt_16": 4.0, "sin_0": 0.0, "cos_0": 1.0, "asin_1": math.pi / 2, "radians_180": math.pi}
    checks = [
        {"check": "Versión de SQLite", "expected": ">= " + ".".join(map(str, MIN_SQLITE_VERSION)), "actual": version,
         "ok": tuple(int(part) for part in version.split(".")) >= MIN_SQLITE_VERSION},
        {"check": "Claves foráneas activadas (PRAGMA foreign_keys)", "expected": 1, "actual": int(foreign_keys),
         "ok": int(foreign_keys) == 1},
    ]
    checks += [
        {"check": f"Función {column.split('_')[0]} ({origin[column.split('_')[0]]})", "expected": round(value, 12),
         "actual": round(float(math_values[column]), 12), "ok": math.isclose(float(math_values[column]), value, abs_tol=1e-12)}
        for column, value in expected_math.items()
    ]
    return pd.DataFrame(checks)


# ---------------------------------------------------------------------------
# Ejecución de scripts y consultas
# ---------------------------------------------------------------------------
def list_objects(conn: sqlite3.Connection) -> pd.DataFrame:
    """Tablas y vistas de la base de datos (sin los objetos internos de SQLite)."""
    return run_query(
        conn,
        "SELECT type, name FROM sqlite_master WHERE type IN ('table', 'view') AND name NOT LIKE 'sqlite_%' ORDER BY type, name",
    )


def run_sql_scripts(conn: sqlite3.Connection, sql_dir: Path, files: tuple[str, ...]) -> pd.DataFrame:
    """Ejecuta cada script en orden y registra el tiempo y los objetos que crea."""
    log = []
    for relative_path in files:
        before = set(list_objects(conn)["name"])
        start = time.perf_counter()
        conn.executescript((sql_dir / relative_path).read_text(encoding="utf-8"))
        conn.commit()
        created = sorted(set(list_objects(conn)["name"]) - before)
        log.append({"script": relative_path, "seconds": round(time.perf_counter() - start, 2), "objects_created": ", ".join(created)})
    return pd.DataFrame(log)


def load_named_queries(sql_file: Path) -> dict[str, str]:
    """Lee un archivo .sql con varias consultas separadas por marcadores '-- name: <nombre>'."""
    parts = QUERY_NAME_PATTERN.split(sql_file.read_text(encoding="utf-8"))
    queries = {}
    for name, body in zip(parts[1::2], parts[2::2]):
        if name in queries:
            raise ValueError(f"Consulta duplicada en {sql_file.name}: {name}")
        queries[name] = body.strip()
    if not queries:
        raise ValueError(f"{sql_file.name} no contiene consultas con nombre")
    return queries


def run_query(conn: sqlite3.Connection, sql: str, params=None) -> pd.DataFrame:
    """Ejecuta una consulta y devuelve el resultado como DataFrame."""
    return pd.read_sql_query(sql, conn, params=params)


def run_named_query(conn: sqlite3.Connection, sql_file: Path, name: str, params=None) -> pd.DataFrame:
    """Ejecuta una de las consultas con nombre de un archivo .sql."""
    return run_query(conn, load_named_queries(sql_file)[name], params)


def run_all_named_queries(conn: sqlite3.Connection, sql_file: Path) -> dict[str, pd.DataFrame]:
    """Ejecuta todas las consultas con nombre de un archivo y devuelve {nombre: DataFrame}."""
    return {name: run_query(conn, sql) for name, sql in load_named_queries(sql_file).items()}


def table_columns(conn: sqlite3.Connection, table: str) -> list[str]:
    """Columnas de una tabla o vista, en el orden en que están definidas."""
    return [row[1] for row in conn.execute(f"PRAGMA table_info({table})")]


def count_rows(conn: sqlite3.Connection, table: str) -> int:
    """Número de filas de una tabla o vista."""
    return conn.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]


# ---------------------------------------------------------------------------
# Staging
# ---------------------------------------------------------------------------
def to_sqlite_values(values: pd.Series) -> list:
    """Convierte una columna de pandas a valores nativos de Python aceptados por sqlite3.

    - Fechas: texto ISO 'YYYY-MM-DD HH:MM:SS' (la comparación de texto equivale a la cronológica).
    - Booleanos: 0 / 1, conservando los nulos como NULL (is_late_delivery).
    - Nulos de cualquier tipo: None (NULL en SQLite). No se imputa ningún valor.
    """
    if pd.api.types.is_datetime64_any_dtype(values):
        converted = values.dt.strftime(PROCESSED_DATETIME_FORMAT)
    elif pd.api.types.is_bool_dtype(values):
        converted = values.astype("Int64")
    else:
        converted = values
    result = []
    for value in converted.astype(object).tolist():
        if value is None or value is pd.NA or (isinstance(value, float) and math.isnan(value)):
            result.append(None)
        elif isinstance(value, np.generic):
            result.append(value.item())
        else:
            result.append(value)
    return result


def load_staging(conn: sqlite3.Connection, datasets: dict[str, pd.DataFrame]) -> pd.DataFrame:
    """Carga cada dataset procesado en su tabla stg_<dataset>, ya creada por el DDL de staging.

    Exige que las columnas coincidan exactamente con las del DDL. Vacía la tabla antes de
    insertar, así que repetir la carga no duplica filas.
    """
    log = []
    for name, df in datasets.items():
        table = STAGING_PREFIX + name
        columns = table_columns(conn, table)
        if not columns:
            raise ValueError(f"No existe la tabla {table}: ejecuta antes {STAGING_DDL_FILE}")
        if sorted(columns) != sorted(df.columns):
            raise ValueError(f"Las columnas de {table} no coinciden con las del CSV procesado")
        rows = list(zip(*(to_sqlite_values(df[column]) for column in columns)))
        with conn:
            conn.execute(f"DELETE FROM {table}")
            conn.executemany(f"INSERT INTO {table} ({', '.join(columns)}) VALUES ({', '.join('?' * len(columns))})", rows)
        log.append({"table": table, "csv_rows": len(df), "staging_rows": count_rows(conn, table), "columns": len(columns)})
    return pd.DataFrame(log)


# ---------------------------------------------------------------------------
# Construcción completa
# ---------------------------------------------------------------------------
def build_database(project_root: Path, fresh: bool = True) -> tuple[sqlite3.Connection, pd.DataFrame]:
    """Construye la base de datos completa (staging → core → vistas → marts → vistas de exportación).

    Devuelve la conexión abierta y un registro de los pasos ejecutados. Todos los scripts son
    idempotentes: con fresh=False se reconstruye sobre el archivo existente sin duplicar datos.
    """
    sql_dir = project_root / SQL_SUBDIR
    conn = open_database(get_database_path(project_root), fresh=fresh)
    environment = check_environment(conn, sql_dir)
    if not environment["ok"].all():
        raise RuntimeError(f"El entorno de SQLite no cumple los requisitos:\n{environment}")
    datasets = load_processed_datasets(project_root / PROCESSED_DATA_SUBDIR)
    log = [run_sql_scripts(conn, sql_dir, (DROP_OBJECTS_FILE, STAGING_DDL_FILE))]
    start = time.perf_counter()
    staging = load_staging(conn, datasets)
    log.append(pd.DataFrame([{"script": "load_staging (Python)", "seconds": round(time.perf_counter() - start, 2),
                              "objects_created": f"{staging['staging_rows'].sum():,} filas en {len(staging)} tablas"}]))
    log.append(run_sql_scripts(conn, sql_dir, CORE_FILES + BASE_VIEW_FILES + MART_FILES + EXPORT_VIEW_FILES))
    return conn, pd.concat(log, ignore_index=True)


# ---------------------------------------------------------------------------
# Exportación para Power BI
# ---------------------------------------------------------------------------
def export_tables(conn: sqlite3.Connection, export_dir: Path, exports: dict = POWER_BI_EXPORTS) -> pd.DataFrame:
    """Exporta cada fuente a CSV (UTF-8 con BOM), ordenada por su clave.

    Los valores se escriben tal como están en SQLite: los enteros siguen siendo enteros y
    NULL se escribe como campo vacío (Power BI lo lee como nulo). Cada archivo se llama
    como la clave del diccionario y se lee de spec["source"] si existe.
    """
    export_dir.mkdir(parents=True, exist_ok=True)
    log = []
    for table, spec in exports.items():
        source = spec.get("source", table)
        columns = [column for column in table_columns(conn, source) if column not in spec["exclude"]]
        missing_key = set(spec["key"]) - set(columns)
        if missing_key:
            raise ValueError(f"La clave de {table} no está entre sus columnas: {missing_key}")
        cursor = conn.execute(f"SELECT {', '.join(columns)} FROM {source} ORDER BY {', '.join(spec['key'])}")
        file_path = export_dir / f"{table}.csv"
        row_count = 0
        with open(file_path, "w", newline="", encoding="utf-8-sig") as file:
            writer = csv.writer(file)
            writer.writerow(columns)
            for row in cursor:
                writer.writerow(["" if value is None else value for value in row])
                row_count += 1
        log.append({"table": table, "source": source, "file": file_path.name, "rows": row_count, "columns": len(columns),
                    "key": " + ".join(spec["key"]), "excluded_columns": ", ".join(spec["exclude"]) or "—"})
    return pd.DataFrame(log)


# ---------------------------------------------------------------------------
# Comparación entre SQL y Python
# ---------------------------------------------------------------------------
def compare_key_sets(python_keys, sql_keys) -> dict:
    """Compara dos conjuntos de claves (pertenencia a un grupo) y cuenta las discrepancias."""
    python_set, sql_set = set(python_keys), set(sql_keys)
    only_python, only_sql = len(python_set - sql_set), len(sql_set - python_set)
    return {"python": len(python_set), "sql": len(sql_set), "only_in_python": only_python, "only_in_sql": only_sql,
            "ok": only_python == 0 and only_sql == 0}


def compare_by_key(python_df: pd.DataFrame, sql_df: pd.DataFrame, key, columns, atol: float = 0.0) -> pd.DataFrame:
    """Compara columna a columna dos tablas unidas por su clave.

    Dos nulos se consideran iguales. Los valores numéricos se comparan con la tolerancia
    absoluta atol; el resto, por igualdad exacta. Devuelve una fila por columna.
    """
    key = [key] if isinstance(key, str) else list(key)
    merged = python_df[key + list(columns)].merge(
        sql_df[key + list(columns)], on=key, how="outer", suffixes=("_python", "_sql"), indicator=True
    )
    rows = []
    for column in columns:
        left, right = merged[f"{column}_python"], merged[f"{column}_sql"]
        both_null = left.isna() & right.isna()
        if pd.api.types.is_numeric_dtype(left) and pd.api.types.is_numeric_dtype(right):
            equal = both_null | (left.astype(float) - right.astype(float)).abs().le(atol)
        else:
            equal = both_null | (left.astype(object) == right.astype(object))
        mismatches = int((~equal.fillna(False) & merged["_merge"].eq("both")).sum())
        rows.append({"column": column, "rows_compared": int(merged["_merge"].eq("both").sum()),
                     "only_in_python": int(merged["_merge"].eq("left_only").sum()),
                     "only_in_sql": int(merged["_merge"].eq("right_only").sum()),
                     "mismatches": mismatches})
    result = pd.DataFrame(rows)
    result["ok"] = result[["only_in_python", "only_in_sql", "mismatches"]].sum(axis=1).eq(0)
    return result
