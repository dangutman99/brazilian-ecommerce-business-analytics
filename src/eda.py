"""Funciones reutilizables para el Exploratory Data Analysis (Fase 4).

Las funciones trabajan sobre los datasets procesados y devuelven DataFrames temporales:
nunca modifican los datos recibidos. Todas las uniones se validan con `validate` para
evitar multiplicaciones de filas.
"""

import numpy as np
import pandas as pd

from src.data_cleaning import aggregate_items_by_order, aggregate_payments_by_order, build_date_sequence_flags

UNKNOWN_CATEGORY_LABEL = "unknown"

# Reglas de secuencia temporal que implican la fecha de entrega al cliente: son las únicas
# inconsistencias que afectan a la clasificación de un pedido como puntual o tardío (D4, D6-D8)
DELIVERY_DATE_RULES = ("delivery_before_carrier", "delivery_before_approval", "delivery_before_purchase")

# Poblaciones del análisis logístico (decisión de la Fase 4)
LOGISTICS_POPULATIONS = {
    "A": "Pedidos delivered con fecha de entrega (referencia, sin excluir inconsistencias)",
    "G_prime": "A sin las inconsistencias que afectan a la fecha de entrega (principal para la puntualidad)",
    "G": "A sin ninguna inconsistencia temporal (leve o grave) ni de estado (sensibilidad)",
    "E": "G sin las entregas de más de 60 días: is_logistically_valid (principal para las duraciones)",
}
EARTH_RADIUS_KM = 6371.0
DEFAULT_PERCENTILES = (0.05, 0.25, 0.50, 0.75, 0.95, 0.99)


# ---------------------------------------------------------------------------
# Tablas analíticas temporales
# ---------------------------------------------------------------------------
def build_order_analysis_table(datasets: dict[str, pd.DataFrame]) -> pd.DataFrame:
    """Construye una tabla temporal con una fila por pedido.

    Une orders con los artículos y pagos agregados por pedido, el cliente (persona y
    ubicación) y la valoración más reciente (is_latest_review). Granularidad: order_id.
    """
    orders = datasets["orders"]
    customers = datasets["customers"][["customer_id", "customer_unique_id", "customer_city", "customer_state"]]
    latest_reviews = datasets["order_reviews"].loc[
        datasets["order_reviews"]["is_latest_review"],
        ["order_id", "review_score", "review_creation_date", "review_answer_timestamp", "has_comment"],
    ]

    order_table = (
        orders.merge(customers, on="customer_id", how="left", validate="one_to_one")
        .merge(aggregate_items_by_order(datasets["order_items"]), on="order_id", how="left", validate="one_to_one")
        .merge(aggregate_payments_by_order(datasets["order_payments"]), on="order_id", how="left", validate="one_to_one")
        .merge(latest_reviews, on="order_id", how="left", validate="one_to_one")
    )
    order_table["purchase_month"] = order_table["order_purchase_timestamp"].dt.to_period("M")
    if len(order_table) != len(orders):
        raise ValueError("La tabla por pedido no tiene una fila por pedido")
    return order_table


def build_item_analysis_table(datasets: dict[str, pd.DataFrame]) -> pd.DataFrame:
    """Construye una tabla temporal con una fila por artículo vendido.

    Añade a order_items el estado y la fecha del pedido, el estado del cliente, la categoría
    del producto (en inglés; 'unknown' si no tiene categoría) y la ubicación del vendedor.
    Granularidad: (order_id, order_item_id).
    """
    orders = datasets["orders"][["order_id", "customer_id", "order_status", "order_purchase_timestamp", "is_in_trend_period"]]
    customers = datasets["customers"][["customer_id", "customer_unique_id", "customer_state", "customer_zip_code_prefix"]]
    products = datasets["products"][["product_id", "product_category_name", "product_weight_g", "has_invalid_measurements"]]
    translation = datasets["product_category_name_translation"][["product_category_name", "product_category_name_english"]]
    sellers = datasets["sellers"][["seller_id", "seller_city", "seller_state", "seller_zip_code_prefix"]]

    item_table = (
        datasets["order_items"]
        .merge(orders, on="order_id", how="left", validate="many_to_one")
        .merge(customers, on="customer_id", how="left", validate="many_to_one")
        .merge(products, on="product_id", how="left", validate="many_to_one")
        .merge(translation, on="product_category_name", how="left", validate="many_to_one")
        .merge(sellers, on="seller_id", how="left", validate="many_to_one")
    )
    # Etiqueta explícita solo para el análisis: el dato procesado conserva el nulo (B3)
    item_table["category"] = item_table["product_category_name_english"].fillna(UNKNOWN_CATEGORY_LABEL)
    item_table["purchase_month"] = item_table["order_purchase_timestamp"].dt.to_period("M")
    if len(item_table) != len(datasets["order_items"]):
        raise ValueError("La tabla por artículo no tiene una fila por artículo")
    return item_table


# ---------------------------------------------------------------------------
# Poblaciones del análisis logístico
# ---------------------------------------------------------------------------
def build_logistics_populations(orders_df: pd.DataFrame) -> pd.DataFrame:
    """Devuelve una máscara booleana por población logística (columnas A, G_prime, G y E).

    - A: pedidos 'delivered' con fecha de entrega al cliente.
    - G_prime: A sin las inconsistencias que implican la fecha de entrega (DELIVERY_DATE_RULES).
      Es la población principal de puntualidad: solo excluye los registros cuya inconsistencia
      afecta a la comparación entre la fecha de entrega y la fecha estimada.
    - G: A sin ninguna inconsistencia temporal ni de estado (exclusión más amplia, sensibilidad).
    - E: is_logistically_valid, es decir, G sin las entregas de más de 60 días (duraciones).
    Las reglas de secuencia se recalculan a partir de las fechas, sin modificarlas.
    """
    population_a = orders_df["order_status"].eq("delivered") & orders_df["order_delivered_customer_date"].notna()
    affects_delivery_date = build_date_sequence_flags(orders_df)[list(DELIVERY_DATE_RULES)].any(axis=1)
    return pd.DataFrame(
        {
            "A": population_a,
            "G_prime": population_a & ~affects_delivery_date,
            "G": population_a & ~orders_df["has_inconsistent_dates"] & ~orders_df["has_status_inconsistency"],
            "E": orders_df["is_logistically_valid"],
        },
        index=orders_df.index,
    )


def summarize_late_rate(orders_df: pd.DataFrame, population: pd.Series, by=None) -> pd.DataFrame:
    """Tasa de entregas tardías con numerador y denominador explícitos sobre una población.

    Numerador: pedidos de la población con is_late_delivery = True.
    Denominador: pedidos de la población (todos tienen is_late_delivery definido).
    """
    subset = orders_df[population]
    if subset["is_late_delivery"].isna().any():
        raise ValueError("La población contiene pedidos sin is_late_delivery definido")
    is_late = subset["is_late_delivery"].astype(bool)
    grouped = is_late.groupby(subset[by] if by is not None else np.zeros(len(subset)), observed=True)
    table = pd.DataFrame({"late_orders": grouped.sum().astype(int), "delivered_orders": grouped.size()})
    table["late_rate_pct"] = np.round(table["late_orders"] / table["delivered_orders"] * 100, 2)
    return table if by is not None else table.reset_index(drop=True)


# ---------------------------------------------------------------------------
# Resúmenes estadísticos
# ---------------------------------------------------------------------------
def summarize_distribution(values: pd.Series, percentiles: tuple = DEFAULT_PERCENTILES) -> pd.Series:
    """Resume una variable numérica: recuento, media, desviación, percentiles y extremos."""
    clean_values = values.dropna().astype(float)
    summary = {"count": len(clean_values), "mean": clean_values.mean(), "std": clean_values.std()}
    summary["min"] = clean_values.min()
    summary.update({f"p{int(p * 100)}": clean_values.quantile(p) for p in percentiles})
    summary["max"] = clean_values.max()
    return pd.Series(summary).round(2)


def build_share_table(values: pd.Series, name: str = "records", sort_by_index: bool = False) -> pd.DataFrame:
    """Frecuencia absoluta, porcentaje y porcentaje acumulado de una variable categórica.

    Por defecto se ordena por frecuencia. Con sort_by_index=True se ordena por el valor
    (útil para variables ordinales como puntuaciones o cuotas) y el acumulado sigue ese orden.
    """
    counts = values.value_counts(dropna=False)
    if sort_by_index:
        counts = counts.sort_index()
    table = counts.to_frame(name)
    table["share_pct"] = np.round(counts / counts.sum() * 100, 2)
    table["cumulative_pct"] = np.round(table["share_pct"].cumsum(), 2)
    return table


def add_share_column(df: pd.DataFrame, column: str, share_name: str | None = None) -> pd.DataFrame:
    """Añade el porcentaje que representa cada fila sobre el total de una columna."""
    result = df.copy()
    result[share_name or f"{column}_share_pct"] = np.round(result[column] / result[column].sum() * 100, 2)
    return result


def top_share(values: pd.Series, top_fraction: float) -> float:
    """Porcentaje del total que concentra la fracción superior de los valores (p. ej., el 10 %)."""
    sorted_values = values.dropna().sort_values(ascending=False)
    top_count = max(1, int(np.ceil(len(sorted_values) * top_fraction)))
    return round(sorted_values.iloc[:top_count].sum() / sorted_values.sum() * 100, 2)


def spearman_correlation(x: pd.Series, y: pd.Series) -> float:
    """Correlación de Spearman: correlación de Pearson calculada sobre los rangos de cada variable.

    Se implementa con Pandas para no depender de SciPy. Los empates reciben su rango medio.
    """
    valid = pd.concat([x, y], axis=1).dropna()
    return valid.iloc[:, 0].rank().corr(valid.iloc[:, 1].rank())


def complete_monthly_index(df: pd.DataFrame, start: str, end: str) -> pd.DataFrame:
    """Reindexa una tabla mensual para incluir todos los meses del periodo (sin huecos)."""
    months = pd.period_range(start, end, freq="M")
    return df.reindex(months).rename_axis("month")


# ---------------------------------------------------------------------------
# Geografía aproximada
# ---------------------------------------------------------------------------
def haversine_km(lat_1: pd.Series, lng_1: pd.Series, lat_2: pd.Series, lng_2: pd.Series) -> pd.Series:
    """Distancia aproximada en línea recta (km) entre dos pares de coordenadas."""
    lat_1, lng_1, lat_2, lng_2 = (np.radians(values.astype(float)) for values in (lat_1, lng_1, lat_2, lng_2))
    a = np.sin((lat_2 - lat_1) / 2) ** 2 + np.cos(lat_1) * np.cos(lat_2) * np.sin((lng_2 - lng_1) / 2) ** 2
    return 2 * EARTH_RADIUS_KM * np.arcsin(np.sqrt(a))
