"""Verificación de las cifras del informe de conclusiones (Fase 7).

Recalcula desde las exportaciones validadas de la Fase 5 (`data/analytics/exports/`) cada cifra
citada en `reports/business_insights_report.md` y la compara con el valor publicado, al mismo
número de decimales. También genera las dos tablas nuevas de la Fase 7:

- el desglose de la variación de pedidos y Gross Sales Value entre enero-abril y mayo-agosto de
  2018, por estado del cliente y por categoría;
- la holgura entre el plazo real y el prometido por estado y por ruta.

Solo lee archivos: no escribe ni modifica datos, exportaciones ni ningún otro archivo.
Usa únicamente pandas y la biblioteca estándar.

Uso (desde la raíz del repositorio):

    python src/insights_check.py            # validaciones + resumen
    python src/insights_check.py --details  # además, las tablas completas de la Fase 7

Ejecutado como archivo no crea `src/__pycache__`: solo importa pandas y la biblioteca estándar.

Devuelve el código 0 si todas las cifras coinciden y 1 si alguna no coincide.
"""

from __future__ import annotations

import argparse
import math
import sys
from dataclasses import dataclass, field
from pathlib import Path

import pandas as pd

PROJECT_ROOT = Path(__file__).resolve().parents[1]
EXPORTS_DIR = PROJECT_ROOT / "data" / "analytics" / "exports"

DELIVERED = "delivered"
TREND_START, TREND_END = "2017-01", "2018-08"          # periodo de tendencias (D1)
PEAK_MONTHS = ["2017-11", "2018-02", "2018-03"]         # picos logísticos (Fase 4)
P1_2018 = ["2018-01", "2018-02", "2018-03", "2018-04"]  # enero-abril de 2018
P2_2018 = ["2018-05", "2018-06", "2018-07", "2018-08"]  # mayo-agosto de 2018
MIN_SEGMENT_ORDERS = 300                                # volumen mínimo para interpretar una variación
NOT_COMPLETED = ["undelivered_overdue", "not_shipped", "unavailable", "canceled"]


# ---------------------------------------------------------------------------
# Registro de comprobaciones
# ---------------------------------------------------------------------------
@dataclass
class Check:
    section: str
    name: str
    expected: float
    actual: float
    decimals: int

    @property
    def ok(self) -> bool:
        if self.actual is None or (isinstance(self.actual, float) and math.isnan(self.actual)):
            return False
        return abs(round(float(self.actual), self.decimals) - float(self.expected)) < 0.5 * 10 ** (-self.decimals) + 1e-9


@dataclass
class CheckLog:
    checks: list[Check] = field(default_factory=list)

    def add(self, section: str, name: str, expected: float, actual: float, decimals: int = 0) -> None:
        self.checks.append(Check(section, name, expected, actual, decimals))

    def ratio(self, section: str, name: str, numerator: float, denominator: float,
              expected_num: float, expected_den: float, expected_pct: float, decimals: int = 2) -> None:
        """Comprueba numerador, denominador y porcentaje de una misma cifra."""
        self.add(section, f"{name}: numerador", expected_num, numerator)
        self.add(section, f"{name}: denominador", expected_den, denominator)
        self.add(section, f"{name}: %", expected_pct, numerator / denominator * 100, decimals)

    @property
    def failures(self) -> list[Check]:
        return [c for c in self.checks if not c.ok]


def fmt(value: float, decimals: int) -> str:
    return f"{value:,.{decimals}f}"


# ---------------------------------------------------------------------------
# Carga (solo lectura)
# ---------------------------------------------------------------------------
def load_tables(exports_dir: Path = EXPORTS_DIR) -> dict[str, pd.DataFrame]:
    """Lee las exportaciones necesarias y prepara las tablas por pedido y por artículo."""
    if not exports_dir.is_dir():
        raise FileNotFoundError(f"No existe {exports_dir}. Genera antes las exportaciones de la Fase 5.")
    read = lambda name, **kw: pd.read_csv(exports_dir / f"{name}.csv", **kw)  # noqa: E731
    orders = read("fact_orders", parse_dates=["order_purchase_timestamp"])
    items = read("fact_order_items")
    payments = read("fact_payments")
    reviews = read("fact_reviews")
    products = read("dim_product", usecols=["product_id", "category_label"])
    sellers = read("dim_seller", usecols=["seller_id", "seller_state"])

    orders["year_month"] = orders["order_purchase_timestamp"].dt.to_period("M").astype(str)
    orders["is_delivered"] = orders["order_status"].eq(DELIVERED)

    items = (items.merge(products, on="product_id", how="left", validate="many_to_one")
                  .merge(sellers, on="seller_id", how="left", validate="many_to_one")
                  .merge(orders[["order_id", "order_status", "customer_state", "year_month"]],
                         on="order_id", how="left", validate="many_to_one"))
    items["gross_sales_value"] = items["price"] + items["freight_value"]
    delivered_items = items[items["order_status"].eq(DELIVERED)]

    # Importes por pedido (D2): solo artículos de pedidos entregados
    order_values = delivered_items.groupby("order_id").agg(
        product_revenue=("price", "sum"), freight_revenue=("freight_value", "sum"),
        gross_sales_value=("gross_sales_value", "sum"))
    orders = orders.merge(order_values, on="order_id", how="left", validate="one_to_one")

    latest = reviews[reviews["is_latest_review"].eq(1)]
    rev = latest.merge(orders, on="order_id", how="left", validate="one_to_one")
    return {"orders": orders, "items": items, "delivered_items": delivered_items, "payments": payments,
            "reviews": rev, "sellers": sellers}


# ---------------------------------------------------------------------------
# Comprobaciones por área
# ---------------------------------------------------------------------------
def check_commercial(t: dict, log: CheckLog) -> None:
    s = "1. Ventas y crecimiento"
    o = t["orders"]
    d = o[o["is_delivered"]]
    log.add(s, "Pedidos totales", 99_441, len(o))
    log.add(s, "Pedidos entregados", 96_478, len(d))
    log.add(s, "Product Revenue (BRL)", 13_221_498.11, d["product_revenue"].sum(), 2)
    log.add(s, "Freight Revenue (BRL)", 2_198_275.64, d["freight_revenue"].sum(), 2)
    log.add(s, "Gross Sales Value (BRL)", 15_419_773.75, d["gross_sales_value"].sum(), 2)
    log.add(s, "Total AOV (BRL)", 159.83, d["gross_sales_value"].sum() / len(d), 2)
    log.add(s, "Product AOV (BRL)", 137.04, d["product_revenue"].sum() / len(d), 2)
    log.add(s, "Flete sobre Gross Sales Value (%)", 14.26, d["freight_revenue"].sum() / d["gross_sales_value"].sum() * 100, 2)
    log.ratio(s, "Pedidos entregados sobre el total", len(d), len(o), 96_478, 99_441, 97.02)
    log.ratio(s, "Pedidos no completados (undelivered_overdue, not_shipped, unavailable, canceled)",
              int(o["delivery_outcome"].isin(NOT_COMPLETED).sum()), len(o), 2_963, 99_441, 2.98)

    trend = d[d["year_month"].between(TREND_START, TREND_END)]
    log.add(s, "Periodo de tendencias: pedidos entregados", 96_211, len(trend))
    log.add(s, "Periodo de tendencias: Gross Sales Value (BRL)", 15_373_120.01, trend["gross_sales_value"].sum(), 2)

    # Interanual enero-agosto
    m17 = [f"2017-{m:02d}" for m in range(1, 9)]
    m18 = [f"2018-{m:02d}" for m in range(1, 9)]
    o17, o18 = o[o["year_month"].isin(m17)], o[o["year_month"].isin(m18)]
    d17, d18 = o17[o17["is_delivered"]], o18[o18["is_delivered"]]
    g17, g18 = d17["gross_sales_value"].sum(), d18["gross_sales_value"].sum()
    log.add(s, "Pedidos ene-ago 2017", 22_968, len(o17))
    log.add(s, "Pedidos ene-ago 2018", 53_991, len(o18))
    log.add(s, "Crecimiento de pedidos ene-ago (%)", 135.07, (len(o18) / len(o17) - 1) * 100, 2)
    log.add(s, "GSV ene-ago 2017 (BRL)", 3_472_898.25, g17, 2)
    log.add(s, "GSV ene-ago 2018 (BRL)", 8_451_584.77, g18, 2)
    log.add(s, "Crecimiento del GSV ene-ago (%)", 143.36, (g18 / g17 - 1) * 100, 2)
    log.add(s, "Crecimiento de pedidos entregados ene-ago (%)", 139.94, (len(d18) / len(d17) - 1) * 100, 2)
    log.add(s, "Variación del Total AOV ene-ago (%)", 1.4, ((g18 / len(d18)) / (g17 / len(d17)) - 1) * 100, 1)

    monthly_orders = o.groupby("year_month").size()
    log.add(s, "Peso de ene-feb 2017 en los pedidos de ene-ago 2017 (%)", 11.23,
            monthly_orders[["2017-01", "2017-02"]].sum() / monthly_orders[m17].sum() * 100, 2)
    late17 = ["2017-09", "2017-10", "2017-11", "2017-12"]
    log.add(s, "Crecimiento consolidado: media mensual sep-dic 2017 → ene-ago 2018 (%)", 22.0,
            (monthly_orders[m18].mean() / monthly_orders[late17].mean() - 1) * 100, 1)

    # Tendencia de 2018: pendiente lineal de los pedidos mensuales (% de la media) con pandas
    y = monthly_orders[m18].reset_index(drop=True).astype(float)
    x = pd.Series(range(len(y)), dtype=float)
    slope = y.cov(x) / x.var()
    log.add(s, "Tendencia lineal de los pedidos en 2018 (% de la media por mes)", -1.88, slope / y.mean() * 100, 2)
    p1, p2 = o[o["year_month"].isin(P1_2018)], o[o["year_month"].isin(P2_2018)]
    log.add(s, "Pedidos ene-abr 2018", 28_147, len(p1))
    log.add(s, "Pedidos may-ago 2018", 25_844, len(p2))
    log.add(s, "Variación de pedidos ene-abr → may-ago 2018 (%)", -8.18, (len(p2) / len(p1) - 1) * 100, 2)
    gp1 = p1.loc[p1["is_delivered"], "gross_sales_value"].sum()
    gp2 = p2.loc[p2["is_delivered"], "gross_sales_value"].sum()
    log.add(s, "GSV ene-abr 2018 (BRL)", 4_297_533.04, gp1, 2)
    log.add(s, "GSV may-ago 2018 (BRL)", 4_154_051.73, gp2, 2)
    log.add(s, "Variación del GSV ene-abr → may-ago 2018 (%)", -3.34, (gp2 / gp1 - 1) * 100, 2)
    log.add(s, "Pedidos no entregados ene-abr 2018 (%)", 2.57, (~p1["is_delivered"]).mean() * 100, 2)
    log.add(s, "Pedidos no entregados may-ago 2018 (%)", 1.88, (~p2["is_delivered"]).mean() * 100, 2)

    # Concentración por pedido
    values = d["gross_sales_value"].sort_values(ascending=False).reset_index(drop=True)
    top_n = math.ceil(len(values) * 0.10)
    log.add(s, "10 % de pedidos de mayor importe: pedidos", 9_648, top_n)
    log.add(s, "10 % de pedidos de mayor importe: GSV (numerador, BRL)", 5_867_310.65, values[:top_n].sum(), 2)
    log.add(s, "10 % de pedidos de mayor importe: GSV total (denominador, BRL)", 15_419_773.75, values.sum(), 2)
    log.add(s, "10 % de pedidos de mayor importe: cuota del GSV (%)", 38.05, values[:top_n].sum() / values.sum() * 100, 2)
    log.add(s, "Mediana del GSV por pedido (BRL)", 105.28, d["gross_sales_value"].median(), 2)

    di = t["delivered_items"]
    high = di["price"] > 200
    low = di["price"] <= 100
    log.add(s, "Artículos de más de 200 BRL: % de unidades", 11.7, high.mean() * 100, 1)
    log.add(s, "Artículos de más de 200 BRL: % del Product Revenue", 43.8, di.loc[high, "price"].sum() / di["price"].sum() * 100, 1)
    # El EDA publica 64,4 %: suma de los tramos ya redondeados (12,25 + 22,72 + 29,38). El valor exacto es 64,34 %.
    log.add(s, "Artículos de 100 BRL o menos: % de unidades (exacto)", 64.34, low.mean() * 100, 2)
    for lo, hi, pct in [(0, 25, 12.25), (25, 50, 22.72), (50, 100, 29.38)]:
        log.add(s, f"[nota] Artículos de ({lo}, {hi}] BRL: % de unidades", pct, ((di["price"] > lo) & (di["price"] <= hi)).mean() * 100, 2)
    log.add(s, "Artículos de 100 BRL o menos: % del Product Revenue", 27.6, di.loc[low, "price"].sum() / di["price"].sum() * 100, 1)


def check_concentration(t: dict, log: CheckLog) -> None:
    s = "2. Categorías y vendedores"
    di = t["delivered_items"]
    total = di["price"].sum()
    cat_exact = di.groupby("category_label")["price"].sum()   # importes exactos (numeradores)
    cat = cat_exact.round(2).sort_values(ascending=False)       # orden por importe al céntimo (Fase 5)
    cum = cat.cumsum() / total * 100
    log.add(s, "Categorías con ventas", 74, len(cat))
    log.add(s, "Cuota de las 10 primeras categorías (%)", 62.43, cum.iloc[9], 2)
    log.add(s, "Cuota de las 20 primeras categorías (%)", 84.06, cum.iloc[19], 2)
    log.add(s, "Product Revenue total (denominador, BRL)", 13_221_498.11, total, 2)
    log.add(s, "Product Revenue de las 10 primeras categorías (numerador, BRL)", 8_254_334.23, cat_exact[cat.index[:10]].sum(), 2)
    log.add(s, "Product Revenue de las 20 primeras categorías (numerador, BRL)", 11_114_648.87, cat_exact[cat.index[:20]].sum(), 2)
    log.add(s, "Cuota exacta de las 10 primeras categorías (%)", 62.43, cat_exact[cat.index[:10]].sum() / total * 100, 2)
    log.add(s, "Cuota exacta de las 20 primeras categorías (%)", 84.06, cat_exact[cat.index[:20]].sum() / total * 100, 2)
    log.add(s, "Categorías necesarias para el 80 %", 18, int((cum < 80).sum()) + 1)
    items_by_cat = di.groupby("category_label").size()
    log.add(s, "watches_gifts: % de las unidades", 5.3, items_by_cat["watches_gifts"] / len(di) * 100, 1)
    log.add(s, "Puesto de bed_bath_table por unidades", 1, int(items_by_cat.rank(ascending=False, method="min")["bed_bath_table"]))
    log.add(s, "Puesto de bed_bath_table por ingresos", 3, int(cat.rank(ascending=False, method="min")["bed_bath_table"]))
    log.add(s, "Puesto de watches_gifts por ingresos", 2, int(cat.rank(ascending=False, method="min")["watches_gifts"]))

    sel_exact = di.groupby("seller_id")["price"].sum()
    sel = sel_exact.round(2).sort_values(ascending=False)
    scum = sel.cumsum() / total * 100
    top = math.ceil(len(sel) * 0.10)
    log.add(s, "Vendedores con ventas entregadas", 2_970, len(sel))
    log.add(s, "Vendedores registrados", 3_095, len(t["sellers"]))
    log.add(s, "10 % superior de vendedores (número)", 297, top)
    log.add(s, "Cuota del 10 % superior de vendedores (%)", 67.11, scum.iloc[top - 1], 2)
    log.add(s, "Product Revenue del 10 % superior de vendedores (numerador, BRL)", 8_873_076.37, sel_exact[sel.index[:top]].sum(), 2)
    log.add(s, "Cuota exacta del 10 % superior de vendedores (%)", 67.11, sel_exact[sel.index[:top]].sum() / total * 100, 2)
    log.add(s, "Vendedores necesarios para el 80 %", 533, int((scum < 80).sum()) + 1)
    log.add(s, "Vendedores para el 80 % (% de 2.970)", 17.95, (int((scum < 80).sum()) + 1) / len(sel) * 100, 2)

    # Ranking de puntualidad: vendedores con 50 o más pedidos de G′ con un único vendedor (umbral aprobado)
    o = t["orders"]
    gp_single = o[o["in_population_g_prime"].eq(1) & o["is_single_seller"].eq(1)]
    seller_of = t["items"].drop_duplicates("order_id")[["order_id", "seller_id"]]
    per_seller = gp_single.merge(seller_of, on="order_id").groupby("seller_id").agg(
        orders=("order_id", "size"), late=("is_late_delivery", "sum"))
    eligible = per_seller[per_seller["orders"] >= 50].copy()
    eligible["rate"] = eligible["late"] / eligible["orders"]
    worst = eligible.sort_values(["rate", "orders"], ascending=False).iloc[0]
    log.add(s, "Vendedores elegibles para el ranking de puntualidad (50+ pedidos)", 415, len(eligible))
    log.ratio(s, "Peor tasa de retraso entre los elegibles", int(worst["late"]), int(worst["orders"]), 22, 72, 30.56)


def check_customers(t: dict, log: CheckLog) -> None:
    s = "3. Clientes"
    o = t["orders"]
    d = o[o["is_delivered"]].copy()
    d["purchase_day"] = d["order_purchase_timestamp"].dt.normalize()
    persons = d.groupby("customer_unique_id").agg(orders=("order_id", "size"), gsv=("gross_sales_value", "sum"),
                                                  first=("order_purchase_timestamp", "min"))
    # Definición aprobada (Fase 4): mismo día u otro día según la fecha del SEGUNDO pedido entregado
    first_two = d.sort_values("order_purchase_timestamp").groupby("customer_unique_id").head(2)
    span = first_two.groupby("customer_unique_id")["purchase_day"].agg(["min", "max"])
    persons["second_on_other_day"] = (span["max"] > span["min"]).reindex(persons.index)
    repeat = persons["orders"] >= 2
    other_day = repeat & persons["second_on_other_day"]
    log.add(s, "Personas con pedidos entregados", 93_358, len(persons))
    log.add(s, "Personas de compra única", 90_557, int((~repeat).sum()))
    log.ratio(s, "Recurrentes (pedidos entregados)", int(repeat.sum()), len(persons), 2_801, 93_358, 3.00)
    log.add(s, "Recurrentes el mismo día natural", 829, int((repeat & ~other_day).sum()))
    log.add(s, "Recurrentes el mismo día: % de los recurrentes", 29.60, (repeat & ~other_day).sum() / repeat.sum() * 100, 2)
    log.ratio(s, "Recompra en otro día natural", int(other_day.sum()), len(persons), 1_972, 93_358, 2.11)
    # Definición alternativa (no aprobada, solo para documentar la discrepancia): algún pedido en otro día
    any_other_day = d.groupby("customer_unique_id")["purchase_day"].nunique().reindex(persons.index) >= 2
    log.ratio(s, "[nota] Personas con pedidos entregados en 2 o más días", int(any_other_day.sum()), len(persons), 2_015, 93_358, 2.16)
    log.add(s, "[nota] Segundo pedido el mismo día pero vuelven otro día", 43, int((any_other_day & ~other_day).sum()))
    log.add(s, "Cuota de ingresos de los recurrentes (%)", 5.60, persons.loc[repeat, "gsv"].sum() / persons["gsv"].sum() * 100, 2)
    log.add(s, "Gasto mediano de un recurrente (BRL)", 225.55, persons.loc[repeat, "gsv"].median(), 2)
    log.add(s, "Gasto mediano de compra única (BRL)", 105.38, persons.loc[~repeat, "gsv"].median(), 2)
    days_to_second = (span["max"] - span["min"]).dt.days.reindex(persons.index)[repeat]
    log.add(s, "Mediana de días naturales hasta la segunda compra (recurrentes)", 29, days_to_second.median(), 0)

    # Retención por cohortes: mes del primer pedido entregado; activos = personas con pedido entregado en cohorte + k
    persons["cohort"] = persons["first"].dt.to_period("M")
    activity = d[["customer_unique_id", "order_purchase_timestamp"]].copy()
    activity["month"] = activity["order_purchase_timestamp"].dt.to_period("M")
    activity = activity.merge(persons["cohort"], left_on="customer_unique_id", right_index=True)
    activity["k"] = (activity["month"] - activity["cohort"]).apply(lambda off: off.n)
    last = pd.Period(TREND_END, "M")
    trend_cohorts = persons[persons["cohort"].between(pd.Period(TREND_START, "M"), last)]
    for k, exp_active, exp_size, exp_pct in [(1, 420, 86_950, 0.48), (12, 36, 21_401, 0.17)]:
        observable = trend_cohorts[trend_cohorts["cohort"] + k <= last]
        active = activity[(activity["k"] == k) & activity["customer_unique_id"].isin(observable.index)]["customer_unique_id"].nunique()
        log.ratio(s, f"Retención en el mes {k}", active, len(observable), exp_active, exp_size, exp_pct)


def check_geography(t: dict, log: CheckLog) -> None:
    s = "4. Geografía, rutas y logística"
    o = t["orders"]
    per_state = o.groupby("customer_state")["customer_unique_id"].nunique()
    log.ratio(s, "Personas en SP (suma de personas por estado)", per_state["SP"], per_state.sum(), 40_302, 96_136, 41.92)
    sel = t["sellers"]
    log.ratio(s, "Vendedores registrados en SP", int(sel["seller_state"].eq("SP").sum()), len(sel), 1_849, 3_095, 59.74)
    d = o[o["is_delivered"]]
    gsv_state = d.groupby("customer_state")["gross_sales_value"].sum()
    log.add(s, "Cuota del GSV de clientes de SP (%)", 37.42, gsv_state["SP"] / gsv_state.sum() * 100, 2)
    di = t["delivered_items"]
    inter_items = di["seller_state"] != di["customer_state"]
    log.ratio(s, "Artículos enviados a otro estado", int(inter_items.sum()), len(di), 70_331, 110_197, 63.82)

    # Ámbito del envío (pedidos con un único vendedor)
    single = o[o["is_single_seller"].eq(1)]
    sd = single[single["is_delivered"]]
    for scope, n_orders, freight in [("inter_state", 60_964, 26.55), ("same_state", 34_239, 15.19)]:
        g = sd[sd["shipping_scope"].eq(scope)]
        log.add(s, f"{scope}: pedidos entregados de un vendedor", n_orders, len(g))
        log.add(s, f"{scope}: flete medio por pedido (BRL)", freight, g["freight_revenue"].sum() / len(g), 2)
    gp = o[o["in_population_g_prime"].eq(1)]
    gps = gp[gp["is_single_seller"].eq(1)]
    for scope, late, base, pct in [("inter_state", 4_961, 60_954, 8.14), ("same_state", 1_559, 34_178, 4.56)]:
        g = gps[gps["shipping_scope"].eq(scope)]
        log.ratio(s, f"Retrasos G′ {scope}", int(g["is_late_delivery"].sum()), len(g), late, base, pct)

    # Distancia (G′, un vendedor, con distancia)
    for band, late, base, pct in [("0-50 km", 518, 11_602, 4.46), ("50-200 km", 597, 12_719, 4.69),
                                  ("200-500 km", 1_934, 29_772, 6.50), ("500-1,000 km", 1_830, 25_385, 7.21),
                                  ("1,000-2,000 km", 923, 9_610, 9.60), (">2,000 km", 673, 5_573, 12.08)]:
        g = gps[gps["distance_band"].eq(band)]
        log.ratio(s, f"Retrasos G′ por distancia {band}", int(g["is_late_delivery"].sum()), len(g), late, base, pct)
    e = o[o["in_population_e"].eq(1) & o["is_single_seller"].eq(1)]
    log.add(s, "Plazo mediano en E, 0-50 km (días)", 5, e.loc[e["distance_band"].eq("0-50 km"), "delivery_time_days"].median(), 0)
    log.add(s, "Plazo mediano en E, más de 2.000 km (días)", 18, e.loc[e["distance_band"].eq(">2,000 km"), "delivery_time_days"].median(), 0)

    # Estados de destino y rutas (G′)
    for state, late, base, pct in [("AL", 85, 397, 21.41), ("MA", 125, 717, 17.43), ("RJ", 1_495, 12_347, 12.11),
                                   ("SP", 1_819, 40_427, 4.50)]:
        g = gp[gp["customer_state"].eq(state)]
        log.ratio(s, f"Retrasos G′ en {state}", int(g["is_late_delivery"].sum()), len(g), late, base, pct)
    route = route_table(t)
    log.add(s, "Puesto de SP → RJ por pedidos entregados", 2, int(route["delivered_orders"].rank(ascending=False, method="min")["SP → RJ"]))
    log.add(s, "Puesto de SP → RJ por número de retrasos G′", 2, int(route["late"].rank(ascending=False, method="min")["SP → RJ"]))
    for r, n_deliv, late, base, pct in [("SP → RJ", 8_048, 1_147, 8_046, 14.26), ("SP → SP", 30_318, 1_424, 30_260, 4.71)]:
        log.add(s, f"Ruta {r}: pedidos entregados", n_deliv, route.loc[r, "delivered_orders"])
        log.ratio(s, f"Ruta {r}: retrasos G′", route.loc[r, "late"], route.loc[r, "deliveries_g_prime"], late, base, pct)


def check_logistics(t: dict, log: CheckLog) -> None:
    s = "5. Puntualidad y plazos"
    o = t["orders"]
    for pop, late, base, pct in [("a", 6_534, 96_470, 6.77), ("g_prime", 6_533, 96_386, 6.78),
                                 ("g", 6_509, 95_082, 6.85), ("e", 6_217, 94_786, 6.56)]:
        g = o[o[f"in_population_{pop}"].eq(1)]
        log.ratio(s, f"Retrasos en la población {pop.upper().replace('_PRIME', '′')}", int(g["is_late_delivery"].sum()), len(g), late, base, pct)
    gp = o[o["in_population_g_prime"].eq(1)]
    in_trend = gp["year_month"].between(TREND_START, TREND_END)
    peaks = gp[gp["year_month"].isin(PEAK_MONTHS)]
    rest = gp[in_trend & ~gp["year_month"].isin(PEAK_MONTHS)]
    outside = gp[~in_trend]
    log.ratio(s, "Retrasos en los picos (2017-11, 2018-02, 2018-03)", int(peaks["is_late_delivery"].sum()), len(peaks), 3_158, 20_846, 15.15)
    log.ratio(s, "Retrasos en el resto del periodo de tendencias", int(rest["is_late_delivery"].sum()), len(rest), 3_372, 75_277, 4.48)
    log.add(s, "Diferencia picos - resto (pp)", 10.67,
            (peaks["is_late_delivery"].mean() - rest["is_late_delivery"].mean()) * 100, 2)
    log.add(s, "Retrasos fuera del periodo de tendencias", 3, int(outside["is_late_delivery"].sum()))
    log.add(s, "Entregas G′ fuera del periodo de tendencias", 263, len(outside))
    e = o[o["in_population_e"].eq(1)]
    log.add(s, "Plazo real mediano en E (días)", 10, e["delivery_time_days"].median(), 0)
    log.add(s, "Plazo prometido mediano en E (días)", 24, e["estimated_delivery_time_days"].median(), 0)
    log.add(s, "Entregas con 7 o más días de adelanto en E (%)", 79.0, e["delivery_delay_days"].le(-7).mean() * 100, 1)

    # Holgura por estado y ruta (análisis nuevo de la Fase 7)
    slack = slack_table(t, "customer_state")
    log.add(s, "Estados con la entrega mediana adelantada respecto al plazo", 27, int((slack["median_delay_days"] < 0).sum()))
    log.add(s, "Diferencia mediana menos adelantada entre estados (E, días)", -10, slack["median_delay_days"].max(), 0)
    log.add(s, "Diferencia mediana más adelantada entre estados (E, días)", -22, slack["median_delay_days"].min(), 0)
    log.add(s, "Estados con el percentil 90 después de la fecha prometida", 10, int((slack["p90_delay_days"] > 0).sum()))
    top9 = slack[slack["deliveries_g_prime"] >= 150].sort_values("late_rate_pct", ascending=False).head(9)
    log.add(s, "De los 9 estados con más retrasos (150+ entregas G′), cuántos tienen el percentil 90 tardío", 9,
            int((top9["p90_delay_days"] > 0).sum()))
    routes = slack_table(t, "route")
    rows = [("estado", "AL", slack, 22, 32, -10, 6.0), ("estado", "MA", slack, 19, 31, -11, 5.2),
            ("estado", "CE", slack, 18, 32, -13, 4.0), ("estado", "BA", slack, 17, 30, -12, 2.0),
            ("estado", "RJ", slack, 12, 25, -13, 2.0), ("estado", "SP", slack, 7, 19, -11, -3.0),
            ("ruta", "SP → RJ", routes, 13, 25, -12, 5.0), ("ruta", "SP → BA", routes, 18, 30, -12, 3.0),
            ("ruta", "SP → SP", routes, 7, 18, -10, -2.0)]
    for kind, key, table, actual, promised, med, p90 in rows:
        log.add(s, f"{kind} {key}: plazo real mediano (E, días)", actual, table.loc[key, "median_actual_days"], 0)
        log.add(s, f"{kind} {key}: plazo prometido mediano (E, días)", promised, table.loc[key, "median_promised_days"], 0)
        log.add(s, f"{kind} {key}: diferencia mediana entrega - fecha prometida (E, días)", med, table.loc[key, "median_delay_days"], 0)
        log.add(s, f"{kind} {key}: percentil 90 de esa diferencia (E, días)", p90, table.loc[key, "p90_delay_days"], 1)
    for key, late, base, pct in [("CE", 176, 1_278, 13.77), ("BA", 396, 3_256, 12.16)]:
        log.ratio(s, f"Retrasos G′ en {key}", slack.loc[key, "late"], slack.loc[key, "deliveries_g_prime"], late, base, pct)
    log.ratio(s, "Retrasos G′ en la ruta SP → BA", routes.loc["SP → BA", "late"], routes.loc["SP → BA", "deliveries_g_prime"], 297, 2_278, 13.04)


def check_satisfaction(t: dict, log: CheckLog) -> None:
    s = "6. Satisfacción (incluye cifras derivadas)"
    r = t["reviews"]
    log.add(s, "Valoraciones (la más reciente por pedido)", 98_673, len(r))
    log.add(s, "Nota media", 4.09, r["review_score"].mean(), 2)
    log.add(s, "Valoraciones de 5 estrellas (%)", 57.77, r["review_score"].eq(5).mean() * 100, 2)
    log.ratio(s, "Valoraciones de 1 estrella", int(r["review_score"].eq(1).sum()), len(r), 11_366, 98_673, 11.52)

    def group(outcome, timing, promise=None):
        g = r[r["delivery_outcome"].eq(outcome) & r["review_timing"].eq(timing)]
        return g if promise is None else g[g["promise_status_at_answer"].eq(promise)]

    for label, g, n, mean in [
        ("Puntual, valorada después", group("on_time", "answered_after_delivery"), 89_263, 4.29),
        ("Tardía, valorada después", group("late", "answered_after_delivery"), 1_907, 3.72),
        ("Valorada antes con el plazo vencido", group("late", "answered_before_delivery", "expired_at_answer"), 4_430, 1.63),
        ("undelivered_overdue", group("undelivered_overdue", "no_delivery_recorded"), 1_032, 2.00),
        ("not_shipped", group("not_shipped", "no_delivery_recorded"), 609, 1.46),
    ]:
        log.add(s, f"{label}: valoraciones", n, len(g))
        log.add(s, f"{label}: nota media", mean, g["review_score"].mean(), 2)
    expired = group("late", "answered_before_delivery", "expired_at_answer")
    log.add(s, "Valorada antes con el plazo vencido: % de 1 estrella", 71.44, expired["review_score"].eq(1).mean() * 100, 2)

    # Cifras derivadas (Fase 7): reparto de las valoraciones de 1 estrella por grupo de entrega
    one = r[r["review_score"].eq(1)]
    total_one = len(one)
    not_completed = r[r["delivery_outcome"].isin(NOT_COMPLETED) & r["review_timing"].eq("no_delivery_recorded")]
    on_time_after = group("on_time", "answered_after_delivery")
    late_after = group("late", "answered_after_delivery")
    failures = r[~r["delivery_outcome"].isin(["on_time", "delivered_without_date"])]
    for label, g, n_rev, n_one, pct_rev, pct_one in [
        ("Plazo vencido sin recibir el pedido", expired, 4_430, 3_165, 4.49, 27.8),
        ("No completados sin entrega registrada", not_completed, 2_835, 2_008, 2.87, 17.7),
        ("Tardía valorada después", late_after, 1_907, 258, 1.93, 2.3),
        ("Puntual valorada después", on_time_after, 89_263, 5_896, 90.46, 51.9),
        ("Cualquier resultado distinto de puntual (tardío o no completado)", failures, 9_222, 5_444, 9.35, 47.9),
    ]:
        k = int(g["review_score"].eq(1).sum())
        log.add(s, f"[derivada] {label}: valoraciones", n_rev, len(g))
        log.add(s, f"[derivada] {label}: % de todas las valoraciones", pct_rev, len(g) / len(r) * 100, 2)
        log.add(s, f"[derivada] {label}: valoraciones de 1 estrella", n_one, k)
        log.add(s, f"[derivada] {label}: % de las {total_one:,} de 1 estrella", pct_one, k / total_one * 100, 1)

    # Pedidos con varios vendedores (pedidos entregados con valoración)
    dr = r[r["order_status"].eq(DELIVERED)]
    multi = dr[dr["sellers_count"] > 1]
    single1 = dr[(dr["sellers_count"] == 1) & (dr["items_count"] == 1)]
    log.add(s, "Varios vendedores: nota media", 2.86, multi["review_score"].mean(), 2)
    log.add(s, "Un vendedor y un artículo: nota media", 4.21, single1["review_score"].mean(), 2)
    on = dr[dr["delivery_outcome"].eq("on_time") & dr["review_timing"].eq("answered_after_delivery")]
    log.add(s, "Puntuales valoradas después, varios vendedores: nota", 2.86, on.loc[on["sellers_count"] > 1, "review_score"].mean(), 2)
    log.add(s, "Puntuales valoradas después, un vendedor: nota", 4.31, on.loc[on["sellers_count"] == 1, "review_score"].mean(), 2)
    o = t["orders"]
    log.add(s, "Pedidos entregados con varios vendedores", 1_275, int((o["is_delivered"] & o["sellers_count"].gt(1)).sum()))


def check_freight_payments(t: dict, log: CheckLog) -> None:
    s = "7. Flete y pagos"
    di = t["delivered_items"]
    ratio = di["freight_value"] / di["price"]
    log.add(s, "Mediana flete/precio en artículos de hasta 25 BRL", 0.73, ratio[di["price"] <= 25].median(), 2)
    log.add(s, "Mediana flete/precio en artículos de más de 1.000 BRL", 0.03, ratio[di["price"] > 1000].median(), 2)
    log.ratio(s, "Artículos con más flete que precio", int((ratio > 1).sum()), len(di), 4_008, 110_197, 3.64)
    p = t["payments"]
    card = p["payment_type"].eq("credit_card")
    log.ratio(s, "Registros de pago con tarjeta de crédito", int(card.sum()), len(p), 76_795, 103_886, 73.92)
    log.add(s, "Importe pagado con tarjeta de crédito (%)", 78.34, p.loc[card, "payment_value"].sum() / p["payment_value"].sum() * 100, 2)
    valid = p[card & p["has_invalid_installments"].eq(0)]
    log.ratio(s, "Pagos con tarjeta a plazos", int(valid["payment_installments"].gt(1).sum()), len(valid), 51_338, 76_793, 66.85)
    log.add(s, "Mediana de cuotas", 3, valid["payment_installments"].median(), 0)
    per_order = p.groupby("order_id").size()
    log.add(s, "Pedidos con un único registro de pago (%)", 97.02, per_order.eq(1).mean() * 100, 2)


# ---------------------------------------------------------------------------
# Tablas nuevas de la Fase 7
# ---------------------------------------------------------------------------
def route_table(t: dict) -> pd.DataFrame:
    """Pedidos entregados y retrasos G′ por ruta (pedidos con un único vendedor)."""
    o = t["orders"]
    # En un pedido de un único vendedor todos los artículos tienen el mismo estado de vendedor
    all_items = t["items"].drop_duplicates("order_id")[["order_id", "seller_state"]]
    single = o[o["is_single_seller"].eq(1)].merge(all_items, on="order_id", how="left")
    single["route"] = single["seller_state"] + " → " + single["customer_state"]
    delivered = single[single["is_delivered"]].groupby("route").size().rename("delivered_orders")
    gp = single[single["in_population_g_prime"].eq(1)].groupby("route").agg(
        deliveries_g_prime=("order_id", "size"), late=("is_late_delivery", "sum"))
    return pd.concat([delivered, gp], axis=1).fillna(0).astype(int)


def slack_table(t: dict, by: str) -> pd.DataFrame:
    """Diferencia entre la entrega real y la fecha prometida (días, población E) y retrasos (G′).

    delivery_delay_days < 0 significa que el pedido llegó antes de la fecha prometida.
    by = "customer_state" (todos los pedidos) o "route" (pedidos con un único vendedor).
    """
    o = t["orders"]
    if by == "route":
        first_seller = t["items"].drop_duplicates("order_id")[["order_id", "seller_state"]]
        o = o[o["is_single_seller"].eq(1)].merge(first_seller, on="order_id", how="left")
        o["route"] = o["seller_state"] + " → " + o["customer_state"]
    e = o[o["in_population_e"].eq(1)]
    gp = o[o["in_population_g_prime"].eq(1)]
    out = e.groupby(by).agg(
        orders_e=("order_id", "size"),
        median_actual_days=("delivery_time_days", "median"),
        median_promised_days=("estimated_delivery_time_days", "median"),
        median_delay_days=("delivery_delay_days", "median"),
        p90_delay_days=("delivery_delay_days", lambda v: v.quantile(0.9)),
        early_7_days_pct=("delivery_delay_days", lambda v: v.le(-7).mean() * 100))
    late = gp.groupby(by).agg(deliveries_g_prime=("order_id", "size"), late=("is_late_delivery", "sum"))
    out = out.join(late)
    out["late_rate_pct"] = out["late"] / out["deliveries_g_prime"] * 100
    return out.sort_values("late_rate_pct", ascending=False)


def decompose_2018(t: dict) -> dict[str, pd.DataFrame]:
    """Variación de pedidos y GSV de enero-abril a mayo-agosto de 2018 por estado y por categoría.

    - Pedidos: todos los estados (mismo criterio que la Fase 4), por mes de compra.
    - GSV: price + freight_value de los artículos de pedidos entregados (D2).
    - Por estado: estado del cliente. Pedidos y GSV son aditivos: las contribuciones suman 100 %.
    - Por categoría: el GSV es aditivo (se reparte por artículo). Los pedidos son pedidos distintos
      con al menos un artículo de la categoría: un pedido con varias categorías cuenta en cada una,
      y se excluyen los pedidos sin artículos. Por eso sus contribuciones no suman exactamente 100 %.
    - contribution_pct = variación del segmento / variación total × 100. Positiva = explica la caída;
      negativa = la compensa.
    - small_sample = menos de MIN_SEGMENT_ORDERS pedidos en enero-abril: la variación % no se interpreta.
    """
    o = t["orders"]
    period = o["year_month"].map(lambda m: "jan_apr" if m in P1_2018 else ("may_aug" if m in P2_2018 else None))
    o = o.assign(period=period)[period.notna()]
    items = t["items"].merge(o[["order_id", "period"]], on="order_id", how="inner")
    delivered_items = items[items["order_status"].eq(DELIVERED)]

    def table(counts: pd.DataFrame, base_orders: pd.Series, total_delta: float) -> pd.DataFrame:
        counts = counts.reindex(columns=["jan_apr", "may_aug"], fill_value=0)
        counts["change"] = counts["may_aug"] - counts["jan_apr"]
        counts["change_pct"] = counts["change"] / counts["jan_apr"].where(counts["jan_apr"] > 0) * 100
        counts["contribution_pct"] = counts["change"] / total_delta * 100
        counts["small_sample"] = base_orders.reindex(counts.index).fillna(0) < MIN_SEGMENT_ORDERS
        return counts.sort_values("change")

    state_orders = o.groupby(["customer_state", "period"]).size().unstack(fill_value=0)
    state_gsv = delivered_items.groupby(["customer_state", "period"])["gross_sales_value"].sum().unstack(fill_value=0)
    cat_orders = items.groupby(["category_label", "period"])["order_id"].nunique().unstack(fill_value=0)
    cat_gsv = delivered_items.groupby(["category_label", "period"])["gross_sales_value"].sum().unstack(fill_value=0)
    orders_with_items = items.groupby("period")["order_id"].nunique()

    base_state = state_orders.get("jan_apr", pd.Series(dtype=float))
    base_cat = cat_orders.get("jan_apr", pd.Series(dtype=float))
    return {
        "state_orders": table(state_orders, base_state, state_orders["may_aug"].sum() - state_orders["jan_apr"].sum()),
        "state_gsv": table(state_gsv, base_state, state_gsv["may_aug"].sum() - state_gsv["jan_apr"].sum()),
        "category_orders": table(cat_orders, base_cat, orders_with_items["may_aug"] - orders_with_items["jan_apr"]),
        "category_gsv": table(cat_gsv, base_cat, cat_gsv["may_aug"].sum() - cat_gsv["jan_apr"].sum()),
        "orders_with_items": orders_with_items,
        "multi_category_orders": items.groupby(["period", "order_id"])["category_label"].nunique().gt(1).groupby("period").sum(),
    }


def check_2018(t: dict, log: CheckLog, dec: dict) -> None:
    s = "8. Desglose ene-abr → may-ago 2018 (análisis nuevo)"
    so, sg, co, cg = dec["state_orders"], dec["state_gsv"], dec["category_orders"], dec["category_gsv"]
    log.add(s, "Por estado: suma de variaciones de pedidos = variación total", -2_303, so["change"].sum())
    log.add(s, "Por estado: suma de variaciones de GSV = variación total (BRL)", -143_481.31, sg["change"].sum(), 2)
    log.add(s, "Por categoría: suma de variaciones de GSV = variación total (BRL)", -143_481.31, cg["change"].sum(), 2)
    log.add(s, "Pedidos con artículos ene-abr", 28_036, dec["orders_with_items"]["jan_apr"])
    log.add(s, "Pedidos con artículos may-ago", 25_738, dec["orders_with_items"]["may_aug"])
    log.add(s, "Pedidos con varias categorías ene-abr", 194, dec["multi_category_orders"]["jan_apr"])
    log.add(s, "Pedidos con varias categorías may-ago", 250, dec["multi_category_orders"]["may_aug"])
    log.add(s, "Estados con menos pedidos en may-ago (de 27)", 23, int((so["change"] < 0).sum()))
    log.add(s, "Estados con 300+ pedidos en ene-abr que crecen (solo SP)", 1, int(((~so["small_sample"]) & (so["change"] > 0)).sum()))
    log.add(s, "Peso de SP en los pedidos de ene-abr 2018 (%)", 42.10, so.loc["SP", "jan_apr"] / so["jan_apr"].sum() * 100, 2)
    log.add(s, "Pedidos DF: variación (%)", -0.49, so.loc["DF", "change_pct"], 2)
    log.add(s, "Pedidos PB ene-abr (muestra pequeña)", 136, so.loc["PB", "jan_apr"])
    log.add(s, "GSV PB: variación (%, muestra pequeña)", 76.06, sg.loc["PB", "change_pct"], 2)
    log.add(s, "Pedidos MA: variación (%, muestra pequeña)", -32.08, so.loc["MA", "change_pct"], 2)
    log.add(s, "Pedidos AL: variación (%, muestra pequeña)", -32.79, so.loc["AL", "change_pct"], 2)
    for cat, pct in [("computers_accessories", -38.72), ("sports_leisure", -29.14), ("electronics", -38.60), ("cool_stuff", -44.16)]:
        log.add(s, f"Pedidos {cat}: variación (%)", pct, co.loc[cat, "change_pct"], 2)
    log.add(s, "Productos sin categoría en el origen (category_label = unknown)", 610,
            int(t["items"].drop_duplicates("product_id")["category_label"].eq("unknown").sum()))
    for state, p1, p2, pct, contrib in [("RJ", 3_556, 3_011, -15.33, 23.66), ("MG", 3_332, 2_845, -14.62, 21.15),
                                        ("RS", 1_508, 1_272, -15.65, 10.25), ("SC", 1_069, 836, -21.80, 10.12),
                                        ("PR", 1_483, 1_272, -14.23, 9.16), ("SP", 11_851, 12_010, 1.34, -6.90)]:
        log.add(s, f"Pedidos {state} ene-abr", p1, so.loc[state, "jan_apr"])
        log.add(s, f"Pedidos {state} may-ago", p2, so.loc[state, "may_aug"])
        log.add(s, f"Pedidos {state}: variación (%)", pct, so.loc[state, "change_pct"], 2)
        log.add(s, f"Pedidos {state}: contribución (%)", contrib, so.loc[state, "contribution_pct"], 2)
    log.add(s, "Contribución conjunta de RJ, MG, RS, SC y PR a la caída de pedidos (%)", 74.3,
            so.loc[["RJ", "MG", "RS", "SC", "PR"], "contribution_pct"].sum(), 1)
    log.add(s, "Contribución conjunta de las 4 categorías con más caída de pedidos (%)", 107.9,
            co.loc[["computers_accessories", "sports_leisure", "electronics", "cool_stuff"], "contribution_pct"].sum(), 1)
    for state, change, contrib in [("MG", -54_494.10, 38.0), ("RJ", -52_281.81, 36.4), ("PR", -33_866.05, 23.6),
                                   ("RS", -21_782.18, 15.2), ("SC", -20_730.39, 14.4), ("ES", 12_225.00, -8.5),
                                   ("DF", 11_511.57, -8.0), ("SP", 44_437.74, -31.0), ("PB", 21_257.35, -14.8)]:
        log.add(s, f"GSV {state}: variación (BRL)", change, sg.loc[state, "change"], 2)
        log.add(s, f"GSV {state}: contribución (%)", contrib, sg.loc[state, "contribution_pct"], 1)
    for cat, change, contrib in [("computers_accessories", -973, 42.34), ("sports_leisure", -692, 30.11),
                                 ("electronics", -413, 17.97), ("cool_stuff", -401, 17.45),
                                 ("unknown", -363, 15.80), ("telephony", -359, 15.62), ("office_furniture", -186, 8.09),
                                 ("health_beauty", 550, -23.93), ("housewares", 577, -25.11), ("watches_gifts", 407, -17.71)]:
        log.add(s, f"Pedidos {cat}: variación", change, co.loc[cat, "change"])
        log.add(s, f"Pedidos {cat}: contribución (%)", contrib, co.loc[cat, "contribution_pct"], 2)
    for cat, change, contrib in [("computers_accessories", -170_045.65, 118.5), ("sports_leisure", -112_168.33, 78.2),
                                 ("cool_stuff", -62_719.85, 43.7), ("unknown", -51_903.35, 36.2), ("electronics", -15_015.70, 10.5),
                                 ("office_furniture", -45_581.10, 31.8), ("telephony", 32_175.62, -22.4),
                                 ("health_beauty", 109_167.42, -76.1),
                                 ("housewares", 108_348.82, -75.5), ("watches_gifts", 57_405.22, -40.0)]:
        log.add(s, f"GSV {cat}: variación (BRL)", change, cg.loc[cat, "change"], 2)
        log.add(s, f"GSV {cat}: contribución (%)", contrib, cg.loc[cat, "contribution_pct"], 1)


# ---------------------------------------------------------------------------
# Salida
# ---------------------------------------------------------------------------
def print_checks(log: CheckLog) -> None:
    current = None
    for c in log.checks:
        if c.section != current:
            current = c.section
            print(f"\n{current}")
        status = "OK   " if c.ok else "FALLO"
        actual = "—" if c.actual is None else fmt(float(c.actual), c.decimals)
        print(f"  [{status}] {c.name}: esperado {fmt(float(c.expected), c.decimals)} | obtenido {actual}")


def print_details(dec: dict, t: dict) -> None:
    pd.set_option("display.width", 200)
    pd.set_option("display.max_rows", 200)
    titles = {"state_orders": "Pedidos por estado del cliente", "state_gsv": "GSV por estado del cliente (BRL)",
              "category_orders": "Pedidos por categoría (pedidos con al menos un artículo de la categoría)",
              "category_gsv": "GSV por categoría (BRL)"}
    for key, title in titles.items():
        print(f"\n=== {title}: enero-abril → mayo-agosto de 2018 ===")
        print(dec[key].round(2).to_string())
    print("\n=== Plazo real frente a prometido por estado del cliente (E) y retrasos (G′) ===")
    print(slack_table(t, "customer_state").round(2).to_string())
    routes = slack_table(t, "route")
    print("\n=== Lo mismo por ruta, rutas con 1.000 o más entregas G′ de un vendedor ===")
    print(routes[routes["deliveries_g_prime"] >= 1_000].sort_values("deliveries_g_prime", ascending=False).round(2).to_string())


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--details", action="store_true", help="muestra las tablas completas de la Fase 7")
    args = parser.parse_args(argv)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")

    tables = load_tables()
    log = CheckLog()
    check_commercial(tables, log)
    check_concentration(tables, log)
    check_customers(tables, log)
    check_geography(tables, log)
    check_logistics(tables, log)
    check_satisfaction(tables, log)
    check_freight_payments(tables, log)
    decomposition = decompose_2018(tables)
    check_2018(tables, log, decomposition)

    print_checks(log)
    if args.details:
        print_details(decomposition, tables)
    failures = log.failures
    print(f"\nResultado: {len(log.checks) - len(failures)}/{len(log.checks)} cifras coinciden"
          + ("." if not failures else f"; {len(failures)} no coinciden."))
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
