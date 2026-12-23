"""Funciones reutilizables para localizar y cargar los datasets originales de Olist."""

from pathlib import Path

import pandas as pd

RAW_DATA_SUBDIR = Path("data") / "raw"
PROCESSED_DATA_SUBDIR = Path("data") / "processed"
EXPECTED_FILE_COUNT = 9
PROCESSED_FILE_SUFFIX = "_clean"
PROCESSED_DATETIME_FORMAT = "%Y-%m-%d %H:%M:%S"

# Esquema de los datasets procesados: el formato CSV no conserva los tipos, así que se
# restauran al leer (fechas, códigos postales como texto, enteros y booleanos nullable).
PROCESSED_DATE_COLUMNS = {
    "orders": [
        "order_purchase_timestamp",
        "order_approved_at",
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
        "order_estimated_delivery_date",
    ],
    "order_items": ["shipping_limit_date"],
    "order_reviews": ["review_creation_date", "review_answer_timestamp"],
}
PROCESSED_DTYPES = {
    "customers": {"customer_zip_code_prefix": "str"},
    "sellers": {"seller_zip_code_prefix": "str"},
    "geolocation": {"geolocation_zip_code_prefix": "str"},
    "orders": {
        "delivery_time_days": "Int64",
        "estimated_delivery_time_days": "Int64",
        "delivery_delay_days": "Int64",
        "is_late_delivery": "boolean",
        "delivery_outcome": "str",
    },
    "products": {
        column: "Int64"
        for column in [
            "product_name_length",
            "product_description_length",
            "product_photos_qty",
            "product_weight_g",
            "product_length_cm",
            "product_height_cm",
            "product_width_cm",
        ]
    },
}


def get_dataset_name(file_path: Path) -> str:
    """Devuelve un nombre descriptivo del dataset a partir del nombre del archivo."""
    return file_path.stem.removeprefix("olist_").removesuffix("_dataset")


def load_raw_datasets(
    data_dir: Path,
    expected_count: int | None = EXPECTED_FILE_COUNT,
    verbose: bool = True,
) -> dict[str, pd.DataFrame]:
    """Carga todos los CSV de una carpeta en un diccionario {nombre: DataFrame}.

    Se usa la codificación 'utf-8-sig' para eliminar el BOM presente en
    product_category_name_translation.csv sin afectar al resto de archivos.
    """
    csv_files = sorted(data_dir.glob("*.csv"))
    if not csv_files:
        raise FileNotFoundError(f"No se han encontrado archivos CSV en {data_dir}")

    datasets = {}
    for file_path in csv_files:
        dataset_name = get_dataset_name(file_path)
        datasets[dataset_name] = pd.read_csv(file_path, encoding="utf-8-sig")
        if verbose:
            print(f"✔ {file_path.name:<42} → '{dataset_name}'")

    if expected_count is not None and len(datasets) != expected_count:
        raise ValueError(f"Se esperaban {expected_count} archivos y se han cargado {len(datasets)}")

    return datasets


def load_processed_datasets(
    data_dir: Path,
    suffix: str = PROCESSED_FILE_SUFFIX,
    expected_count: int | None = EXPECTED_FILE_COUNT,
) -> dict[str, pd.DataFrame]:
    """Carga los CSV procesados restaurando los tipos de datos definidos en el esquema."""
    csv_files = sorted(data_dir.glob(f"*{suffix}.csv"))
    if expected_count is not None and len(csv_files) != expected_count:
        raise ValueError(f"Se esperaban {expected_count} archivos procesados y hay {len(csv_files)}")

    datasets = {}
    for file_path in csv_files:
        dataset_name = file_path.stem.removesuffix(suffix)
        datasets[dataset_name] = pd.read_csv(
            file_path,
            encoding="utf-8-sig",
            dtype=PROCESSED_DTYPES.get(dataset_name),
            parse_dates=PROCESSED_DATE_COLUMNS.get(dataset_name, False),
            date_format=PROCESSED_DATETIME_FORMAT,
        )
    return datasets


def get_memory_usage_mb(df: pd.DataFrame) -> float:
    """Devuelve el uso de memoria real de un DataFrame en megabytes."""
    return df.memory_usage(deep=True).sum() / 1024**2
