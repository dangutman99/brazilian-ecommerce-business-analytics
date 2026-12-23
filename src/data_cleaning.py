"""Funciones reutilizables de limpieza y preparación de datos (Fase 3).

Todas las funciones devuelven objetos nuevos y no modifican los DataFrames recibidos.
"""

from pathlib import Path

import numpy as np
import pandas as pd

# ---------------------------------------------------------------------------
# Constantes de referencia
# ---------------------------------------------------------------------------
ZIP_CODE_LENGTH = 5
CSV_DATETIME_FORMAT = "%Y-%m-%d %H:%M:%S"

# Límites geográficos aproximados de Brasil (puntos extremos del territorio)
BRAZIL_LAT_RANGE = (-33.75, 5.27)
BRAZIL_LNG_RANGE = (-73.99, -34.79)

# 26 estados + Distrito Federal
BRAZIL_STATES = {
    "AC", "AL", "AP", "AM", "BA", "CE", "DF", "ES", "GO", "MA", "MT", "MS", "MG", "PA",
    "PB", "PR", "PE", "PI", "RJ", "RN", "RS", "RO", "RR", "SC", "SP", "SE", "TO",
}

# Entidades HTML mal codificadas detectadas en geolocation_city
CITY_ENCODING_FIXES = {"%26apos%3b": "'"}

# Abreviaturas de ciudad detectadas en seller_city
CITY_ABBREVIATIONS = {"sbc": "sao bernardo do campo"}

# Secuencia lógica del ciclo de vida de un pedido: (fecha posterior, fecha anterior)
ORDER_DATE_SEQUENCE_RULES = {
    "approved_before_purchase": ("order_approved_at", "order_purchase_timestamp"),
    "carrier_before_purchase": ("order_delivered_carrier_date", "order_purchase_timestamp"),
    "carrier_before_approval": ("order_delivered_carrier_date", "order_approved_at"),
    "delivery_before_carrier": ("order_delivered_customer_date", "order_delivered_carrier_date"),
    "delivery_before_approval": ("order_delivered_customer_date", "order_approved_at"),
    "delivery_before_purchase": ("order_delivered_customer_date", "order_purchase_timestamp"),
}

# Estados de pedidos que no han llegado a enviarse al transportista
NOT_SHIPPED_ORDER_STATUSES = {"created", "approved", "invoiced", "processing"}

# Categorías permitidas de delivery_outcome (Fase 3.1). Un pedido que no encaje en
# ninguna queda como nulo para poder identificarlo, en lugar de forzar su clasificación.
DELIVERY_OUTCOMES = (
    "on_time",
    "late",
    "undelivered_overdue",
    "not_shipped",
    "canceled",
    "unavailable",
    "delivered_without_date",
)

# Umbral que separa las inconsistencias temporales leves (< 24 h) de las graves (>= 24 h)
MINOR_DATE_INCONSISTENCY_THRESHOLD_HOURS = 24


# ---------------------------------------------------------------------------
# Texto
# ---------------------------------------------------------------------------
def remove_accents(values: pd.Series) -> pd.Series:
    """Elimina tildes y diacríticos (por ejemplo, 'são paulo' → 'sao paulo')."""
    return values.str.normalize("NFKD").str.encode("ascii", errors="ignore").str.decode("ascii")


def normalize_whitespace(values: pd.Series) -> pd.Series:
    """Sustituye saltos de línea y espacios múltiples por un único espacio y recorta los extremos."""
    return values.str.replace(r"\s+", " ", regex=True).str.strip()


def clean_free_text(values: pd.Series) -> pd.Series:
    """Normaliza espacios en texto libre y convierte en nulos los textos vacíos."""
    cleaned = normalize_whitespace(values)
    return cleaned.mask(cleaned.eq(""))


def normalize_city_name(values: pd.Series) -> pd.Series:
    """Normaliza nombres de ciudad y devuelve nulo cuando el valor no es una ciudad válida.

    Pasos: minúsculas, corrección de entidades HTML, unificación de apóstrofos, eliminación de
    tildes, eliminación de sufijos de estado ('sao paulo - sp', 'pinhais/pr', 'andira-pr'),
    eliminación de puntos, normalización de espacios y expansión de abreviaturas conocidas.
    Los valores numéricos, correos electrónicos o códigos de estado se consideran inválidos.
    """
    state_codes = "|".join(sorted(state.lower() for state in BRAZIL_STATES))

    cleaned = values.str.lower()
    for wrong_text, right_text in CITY_ENCODING_FIXES.items():
        cleaned = cleaned.str.replace(wrong_text, right_text, regex=False)
    # Los apóstrofos se unifican antes de quitar tildes: '´' se descompondría en un espacio
    cleaned = cleaned.str.replace(r"[´`’]", "'", regex=True)
    cleaned = remove_accents(cleaned)
    # Conservar solo la parte anterior a separadores como '/', '\', ',' o ' - '
    cleaned = cleaned.str.split(r"\s*[/\\,]\s*|\s+-\s+", n=1, regex=True).str[0]
    cleaned = cleaned.str.replace(rf"-({state_codes})$", "", regex=True)
    cleaned = cleaned.str.replace(".", "", regex=False)
    cleaned = normalize_whitespace(cleaned).replace(CITY_ABBREVIATIONS)

    is_invalid = (
        cleaned.str.fullmatch(r"\d+")
        | cleaned.str.contains("@", regex=False)
        | cleaned.isin(state_codes.split("|"))
        | cleaned.eq("")
    )
    # str.split(...).str[0] devuelve dtype object: se restaura el tipo de texto de entrada
    return cleaned.mask(is_invalid.fillna(False)).astype(values.dtype)


def find_contradictory_zip_in_city(original_cities: pd.Series, zip_codes: pd.Series) -> pd.Series:
    """True si el campo ciudad contiene un código postal que no coincide con el registrado.

    Ejemplo: ciudad '04482255' (prefijo 04482) con código postal 22790. En ese caso existe
    evidencia contradictoria sobre la ubicación y la ciudad no debe recuperarse por el código postal.
    """
    digits = original_cities.str.strip()
    is_postal_code = digits.str.fullmatch(r"\d{5}|\d{8}").fillna(False).astype(bool)
    return is_postal_code & digits.str[:ZIP_CODE_LENGTH].ne(zip_codes)


def recover_city_from_zip(
    cities: pd.Series,
    zip_codes: pd.Series,
    city_by_zip: pd.Series,
    blocked: pd.Series | None = None,
) -> pd.Series:
    """Rellena las ciudades nulas con la ciudad del código postal, salvo en los registros bloqueados.

    Los registros bloqueados (evidencia contradictoria) se mantienen como nulo (ciudad desconocida).
    """
    candidates = zip_codes.map(city_by_zip)
    if blocked is not None:
        candidates = candidates.mask(blocked)
    # Se conserva el tipo texto original: fillna con el resultado de map lo convertiría en object
    return cities.fillna(candidates).astype(cities.dtype)


def flag_modified_values(original: pd.Series, final: pd.Series) -> pd.Series:
    """True si el valor final difiere del original (dos nulos se consideran iguales)."""
    both_missing = original.isna() & final.isna()
    return ~(original.eq(final).fillna(False) | both_missing)


# ---------------------------------------------------------------------------
# Tipos de datos
# ---------------------------------------------------------------------------
def format_zip_code(values: pd.Series) -> pd.Series:
    """Convierte prefijos de código postal numéricos en texto de 5 dígitos con ceros iniciales."""
    return values.astype("int64").astype(str).str.zfill(ZIP_CODE_LENGTH)


def convert_integer_like_columns(df: pd.DataFrame, columns: list[str]) -> pd.DataFrame:
    """Convierte columnas float con valores enteros (y nulos) al tipo entero nullable Int64."""
    converted_df = df.copy()
    for column in columns:
        non_null_values = converted_df[column].dropna()
        if not np.all(np.mod(non_null_values, 1) == 0):
            raise ValueError(f"La columna '{column}' contiene decimales y no puede convertirse a entero")
        converted_df[column] = converted_df[column].astype("Int64")
    return converted_df


# ---------------------------------------------------------------------------
# Geolocalización
# ---------------------------------------------------------------------------
def flag_coordinates_outside_brazil(lat: pd.Series, lng: pd.Series) -> pd.Series:
    """Devuelve True cuando la coordenada queda fuera de los límites geográficos de Brasil."""
    return ~lat.between(*BRAZIL_LAT_RANGE) | ~lng.between(*BRAZIL_LNG_RANGE)


def most_frequent_by_group(df: pd.DataFrame, group_column: str, value_column: str) -> pd.Series:
    """Devuelve el valor más frecuente de cada grupo (empates resueltos por orden alfabético)."""
    counts = df.groupby([group_column, value_column]).size().rename("count").reset_index()
    counts = counts.sort_values([group_column, "count", value_column], ascending=[True, False, True])
    return counts.drop_duplicates(group_column).set_index(group_column)[value_column]


def aggregate_geolocation_by_zip(
    geolocation_df: pd.DataFrame,
    zip_column: str = "geolocation_zip_code_prefix",
) -> pd.DataFrame:
    """Agrega la geolocalización a una fila por código postal.

    Espera un DataFrame con el código postal ya formateado, la ciudad normalizada y las
    coordenadas inválidas sustituidas por nulos.
    - Latitud y longitud: mediana de los puntos distintos válidos (robusta ante valores extremos).
    - Ciudad y estado: valor más frecuente entre todos los registros del código postal.
    - geolocation_point_count: número de puntos distintos válidos utilizados.
    """
    distinct_points = geolocation_df.dropna(subset=["geolocation_lat", "geolocation_lng"]).drop_duplicates(
        subset=[zip_column, "geolocation_lat", "geolocation_lng"]
    )
    coordinates = distinct_points.groupby(zip_column).agg(
        geolocation_lat=("geolocation_lat", "median"),
        geolocation_lng=("geolocation_lng", "median"),
        geolocation_point_count=("geolocation_lat", "size"),
    )

    aggregated = pd.DataFrame(index=pd.Index(sorted(geolocation_df[zip_column].unique()), name=zip_column))
    aggregated = aggregated.join(coordinates)
    aggregated["geolocation_city"] = most_frequent_by_group(geolocation_df.dropna(subset=["geolocation_city"]), zip_column, "geolocation_city")
    aggregated["geolocation_state"] = most_frequent_by_group(geolocation_df, zip_column, "geolocation_state")
    aggregated["geolocation_point_count"] = aggregated["geolocation_point_count"].fillna(0).astype("int64")

    column_order = ["geolocation_lat", "geolocation_lng", "geolocation_city", "geolocation_state", "geolocation_point_count"]
    return aggregated[column_order].reset_index()


# ---------------------------------------------------------------------------
# Pedidos: indicadores de calidad y variables logísticas
# ---------------------------------------------------------------------------
def build_date_sequence_flags(orders_df: pd.DataFrame) -> pd.DataFrame:
    """Devuelve una columna booleana por cada regla de secuencia temporal incumplida.

    Las comparaciones con fechas nulas devuelven False: solo se evalúan pares completos.
    """
    return pd.DataFrame(
        {rule: orders_df[later] < orders_df[earlier] for rule, (later, earlier) in ORDER_DATE_SEQUENCE_RULES.items()}
    )


def build_status_inconsistency_flag(orders_df: pd.DataFrame) -> pd.Series:
    """True si el estado no es coherente con las fechas registradas.

    - Pedido 'delivered' sin fecha de aprobación, envío o entrega.
    - Pedido no entregado que tiene fecha de entrega al cliente.
    """
    is_delivered = orders_df["order_status"].eq("delivered")
    delivery_dates = ["order_approved_at", "order_delivered_carrier_date", "order_delivered_customer_date"]
    delivered_missing_dates = is_delivered & orders_df[delivery_dates].isna().any(axis=1)
    undelivered_with_delivery = ~is_delivered & orders_df["order_delivered_customer_date"].notna()
    return delivered_missing_dates | undelivered_with_delivery


def calendar_days_between(end: pd.Series, start: pd.Series) -> pd.Series:
    """Diferencia en días naturales entre dos fechas (ignora la hora). Entero nullable."""
    return (end.dt.normalize() - start.dt.normalize()).dt.days.astype("Int64")


def build_date_inconsistency_severity(
    orders_df: pd.DataFrame,
    threshold_hours: float = MINOR_DATE_INCONSISTENCY_THRESHOLD_HOURS,
) -> pd.DataFrame:
    """Clasifica las inconsistencias de la secuencia de fechas según su magnitud.

    Para cada pedido se toma el mayor desfase (en horas) entre todas las reglas incumplidas:
    - has_minor_date_inconsistency: todas las reglas incumplidas tienen un desfase < threshold_hours.
    - has_major_date_inconsistency: alguna regla incumplida tiene un desfase >= threshold_hours.
    Ambas son excluyentes y su unión equivale a has_inconsistent_dates. No modifica ninguna fecha.
    """
    gap_hours = pd.DataFrame(
        {
            rule: (orders_df[earlier] - orders_df[later]).dt.total_seconds().div(3600).where(
                orders_df[later] < orders_df[earlier]
            )
            for rule, (later, earlier) in ORDER_DATE_SEQUENCE_RULES.items()
        }
    )
    max_gap_hours = gap_hours.max(axis=1)
    return pd.DataFrame(
        {
            "has_minor_date_inconsistency": max_gap_hours.lt(threshold_hours).fillna(False).astype(bool),
            "has_major_date_inconsistency": max_gap_hours.ge(threshold_hours).fillna(False).astype(bool),
        }
    )


def add_delivery_features(orders_df: pd.DataFrame) -> pd.DataFrame:
    """Añade las variables logísticas derivadas (en días naturales).

    - delivery_time_days: compra → entrega al cliente.
    - estimated_delivery_time_days: compra → fecha estimada de entrega.
    - delivery_delay_days: entrega real − fecha estimada (negativo = entrega anticipada).
    - is_late_delivery (D4): entrega en un día posterior al estimado. Solo se calcula para
      pedidos con order_status = 'delivered' y fecha de entrega; en el resto es nulo.
    """
    featured_df = orders_df.copy()
    purchase = featured_df["order_purchase_timestamp"]
    delivered = featured_df["order_delivered_customer_date"]
    estimated = featured_df["order_estimated_delivery_date"]

    featured_df["delivery_time_days"] = calendar_days_between(delivered, purchase)
    featured_df["estimated_delivery_time_days"] = calendar_days_between(estimated, purchase)
    featured_df["delivery_delay_days"] = calendar_days_between(delivered, estimated)

    is_evaluable = featured_df["order_status"].eq("delivered") & delivered.notna() & estimated.notna()
    is_late = (featured_df["delivery_delay_days"] > 0).astype("boolean")
    featured_df["is_late_delivery"] = is_late.where(is_evaluable, pd.NA)
    return featured_df


def build_delivery_outcome(orders_df: pd.DataFrame, data_cutoff: pd.Timestamp) -> pd.Series:
    """Clasifica cada pedido en una de las categorías de DELIVERY_OUTCOMES.

    - on_time / late: 'delivered' con fecha de entrega (late si el día de entrega es posterior
      al día estimado, D4).
    - delivered_without_date: 'delivered' sin fecha de entrega.
    - undelivered_overdue: 'shipped', sin fecha de entrega y con la fecha estimada anterior al
      corte del dataset.
    - not_shipped: estado anterior al envío (NOT_SHIPPED_ORDER_STATUSES), sin fecha de envío
      ni de entrega y con la fecha estimada anterior al corte.
    - canceled / unavailable: según order_status, aunque el pedido tenga fechas registradas.
    Los pedidos que no cumplen ninguna condición quedan como nulo (sin clasificar).
    """
    status = orders_df["order_status"]
    delivered = orders_df["order_delivered_customer_date"]
    carrier = orders_df["order_delivered_carrier_date"]
    estimated = orders_df["order_estimated_delivery_date"]
    delay_days = calendar_days_between(delivered, estimated)
    promise_expired = estimated < data_cutoff.normalize()

    conditions = {
        "canceled": status.eq("canceled"),
        "unavailable": status.eq("unavailable"),
        "delivered_without_date": status.eq("delivered") & delivered.isna(),
        "late": status.eq("delivered") & delivered.notna() & delay_days.gt(0).fillna(False),
        "on_time": status.eq("delivered") & delivered.notna() & delay_days.le(0).fillna(False),
        "undelivered_overdue": status.eq("shipped") & delivered.isna() & promise_expired,
        "not_shipped": status.isin(NOT_SHIPPED_ORDER_STATUSES) & carrier.isna() & delivered.isna() & promise_expired,
    }
    outcome = np.select(
        [mask.to_numpy(dtype=bool) for mask in conditions.values()], list(conditions), default=None
    )
    return pd.Series(outcome, index=orders_df.index, dtype="str")


# ---------------------------------------------------------------------------
# Valoraciones
# ---------------------------------------------------------------------------
def flag_latest_record(df: pd.DataFrame, group_column: str, sort_columns: list[str]) -> pd.Series:
    """Marca con True el registro más reciente de cada grupo según el orden de sort_columns."""
    latest_index = (
        df.sort_values(sort_columns, kind="stable")
        .groupby(group_column, sort=False)
        .tail(1)
        .index
    )
    return pd.Series(df.index.isin(latest_index), index=df.index)


# ---------------------------------------------------------------------------
# Métricas comerciales (D2)
# ---------------------------------------------------------------------------
def aggregate_items_by_order(order_items_df: pd.DataFrame) -> pd.DataFrame:
    """Agrega order_items a una fila por pedido para unirlo sin duplicar importes."""
    return order_items_df.groupby("order_id").agg(
        items_count=("order_item_id", "size"),
        sellers_count=("seller_id", "nunique"),
        product_revenue=("price", "sum"),
        freight_revenue=("freight_value", "sum"),
    ).assign(gross_sales_value=lambda df: df["product_revenue"] + df["freight_revenue"]).reset_index()


def aggregate_payments_by_order(order_payments_df: pd.DataFrame) -> pd.DataFrame:
    """Agrega order_payments a una fila por pedido para unirlo sin duplicar importes."""
    return order_payments_df.groupby("order_id").agg(
        payments_count=("payment_sequential", "size"),
        payment_total=("payment_value", "sum"),
        max_installments=("payment_installments", "max"),
    ).reset_index()


def compute_commercial_kpis(
    orders_df: pd.DataFrame,
    order_items_df: pd.DataFrame,
    order_status: str = "delivered",
) -> pd.Series:
    """Calcula las métricas comerciales aprobadas en D2 para los pedidos con el estado indicado.

    Los artículos se agregan primero a nivel de pedido y se unen con validate='one_to_one'.
    """
    order_totals = aggregate_items_by_order(order_items_df)
    selected_orders = orders_df.loc[orders_df["order_status"].eq(order_status), ["order_id"]].merge(
        order_totals, on="order_id", how="left", validate="one_to_one"
    )
    order_count = selected_orders["order_id"].nunique()
    product_revenue = selected_orders["product_revenue"].sum()
    gross_sales_value = selected_orders["gross_sales_value"].sum()
    return pd.Series(
        {
            "orders": order_count,
            "product_revenue": round(product_revenue, 2),
            "freight_revenue": round(selected_orders["freight_revenue"].sum(), 2),
            "gross_sales_value": round(gross_sales_value, 2),
            "product_aov": round(product_revenue / order_count, 2),
            "total_aov": round(gross_sales_value / order_count, 2),
        }
    )


# ---------------------------------------------------------------------------
# Validación antes / después
# ---------------------------------------------------------------------------
def compare_before_after(raw_datasets: dict[str, pd.DataFrame], clean_datasets: dict[str, pd.DataFrame]) -> pd.DataFrame:
    """Compara filas, columnas, nulos y duplicados exactos entre los datos originales y los limpios."""
    rows = []
    for name, raw_df in raw_datasets.items():
        clean_df = clean_datasets[name]
        rows.append(
            {
                "dataset": name,
                "rows_before": len(raw_df),
                "rows_after": len(clean_df),
                "columns_before": raw_df.shape[1],
                "columns_after": clean_df.shape[1],
                "nulls_before": int(raw_df.isna().sum().sum()),
                "nulls_after": int(clean_df.isna().sum().sum()),
                "duplicates_before": int(raw_df.duplicated().sum()),
                "duplicates_after": int(clean_df.duplicated().sum()),
            }
        )
    return pd.DataFrame(rows).set_index("dataset")


def compare_dtypes(raw_df: pd.DataFrame, clean_df: pd.DataFrame, renamed_columns: dict[str, str] | None = None) -> pd.DataFrame:
    """Compara los tipos de datos columna a columna, teniendo en cuenta las columnas renombradas."""
    renamed_columns = renamed_columns or {}
    raw_dtypes = raw_df.dtypes.astype(str).rename(index=renamed_columns)
    clean_dtypes = clean_df.dtypes.astype(str)
    comparison = pd.DataFrame({"dtype_before": raw_dtypes, "dtype_after": clean_dtypes}).reindex(clean_df.columns)
    comparison["change"] = np.select(
        [comparison["dtype_before"].isna(), comparison["dtype_before"].ne(comparison["dtype_after"])],
        ["nueva columna", "tipo convertido"],
        default="sin cambios",
    )
    comparison.loc[comparison.index.isin(renamed_columns.values()), "change"] += " (renombrada)"
    return comparison.rename_axis("column")


# ---------------------------------------------------------------------------
# Exportación
# ---------------------------------------------------------------------------
def export_processed_datasets(
    datasets: dict[str, pd.DataFrame],
    output_dir: Path,
    suffix: str = "_clean",
) -> pd.DataFrame:
    """Guarda cada dataset como CSV (UTF-8 con BOM, fechas en formato ISO) y devuelve un resumen."""
    output_dir.mkdir(parents=True, exist_ok=True)
    summary = []
    for name, df in datasets.items():
        file_path = output_dir / f"{name}{suffix}.csv"
        df.to_csv(file_path, index=False, encoding="utf-8-sig", date_format=CSV_DATETIME_FORMAT)
        summary.append(
            {
                "file": file_path.name,
                "rows": len(df),
                "columns": df.shape[1],
                "size_mb": round(file_path.stat().st_size / 1024**2, 2),
            }
        )
    return pd.DataFrame(summary)
