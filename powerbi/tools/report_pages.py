"""Definición de las seis páginas del dashboard en formato PBIR (entrega 2).

Traduce docs/dashboard_specification.md a archivos page.json / visual.json. Cada visual se
construye con funciones auxiliares que generan las estructuras PBIR documentadas por
Microsoft (consultas, filtros, formato y sincronización de segmentadores). Todo el texto
visible está en inglés; los comentarios, en español.

Lo usa build_pbip.py; no se ejecuta por separado.
"""
from __future__ import annotations

import json
from dataclasses import dataclass, field as dc_field

VISUAL_SCHEMA = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/visualContainer/2.4.0/schema.json"
PAGE_SCHEMA = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/page/2.0.0/schema.json"
MEASURES = "_Measures"

# Paleta del tema olist_portfolio_theme.json
NAVY, BLUE, LIGHT_BLUE, AMBER = "#1F3A5F", "#3A7CA5", "#81B1D3", "#EDAE49"
GREEN, RED, GREY, CI_GREY, LIGHT_GREY = "#2E8B57", "#D1495B", "#6C757D", "#9AA3AD", "#C9CED6"
TEXT_DARK = "#1F2933"
TREND_LABEL = "Trend window (Jan 2017 – Aug 2018)"

# ---------------------------------------------------------------------------
# Expresiones PBIR
# ---------------------------------------------------------------------------
def lit(value: str) -> dict:
    return {"expr": {"Literal": {"Value": value}}}


def txt(value: str) -> str:
    """Literal de texto PBIR: comillas simples y apóstrofos duplicados."""
    return "'" + value.replace("'", "''") + "'"


def b(value: bool) -> str:
    return "true" if value else "false"


def color(hex_code: str) -> dict:
    return {"solid": {"color": lit(txt(hex_code))}}


@dataclass(frozen=True)
class Ref:
    kind: str      # "Measure" | "Column" | "Aggregation"
    table: str
    prop: str
    function: int | None = None  # 0 = Sum, 4 = Max (solo Aggregation)


def m(name: str) -> Ref:
    return Ref("Measure", MEASURES, name)


def c(table: str, column: str) -> Ref:
    return Ref("Column", table, column)


def agg(table: str, column: str, function: int) -> Ref:
    return Ref("Aggregation", table, column, function)


AGG_NAMES = {0: ("Sum", "Sum of"), 4: ("Max", "Max of")}


def field(ref: Ref, source: str | None = None) -> dict:
    """Expresión de campo. Con source se usa el alias del From (dentro de filtros)."""
    source_ref = {"Source": source} if source else {"Entity": ref.table}
    column = {"Column": {"Expression": {"SourceRef": source_ref}, "Property": ref.prop}}
    if ref.kind == "Measure":
        return {"Measure": {"Expression": {"SourceRef": source_ref}, "Property": ref.prop}}
    if ref.kind == "Column":
        return column
    return {"Aggregation": {"Expression": column, "Function": ref.function}}


def query_ref(ref: Ref) -> str:
    if ref.kind == "Aggregation":
        return f"{AGG_NAMES[ref.function][0]}({ref.table}.{ref.prop})"
    return f"{ref.table}.{ref.prop}"


def proj(ref: Ref, display: str | None = None) -> dict:
    native = ref.prop if ref.kind != "Aggregation" else f"{AGG_NAMES[ref.function][1]} {ref.prop}"
    projection = {"field": field(ref), "queryRef": query_ref(ref), "nativeQueryRef": native}
    if display:
        projection["displayName"] = display
    return projection


# ---------------------------------------------------------------------------
# Filtros de visual
# ---------------------------------------------------------------------------
def f_in(name: str, ref: Ref, values: list[str]) -> dict:
    """Filtro básico: columna IN valores (literales PBIR ya codificados: '1L', "'texto'")."""
    return {
        "name": name, "field": field(ref), "type": "Categorical", "howCreated": "User",
        "filter": {"Version": 2, "From": [{"Name": "t", "Entity": ref.table, "Type": 0}],
                   "Where": [{"Condition": {"In": {"Expressions": [field(ref, "t")],
                                                   "Values": [[{"Literal": {"Value": v}}] for v in values]}}}]},
    }


def f_not_blank(name: str, ref: Ref) -> dict:
    return {
        "name": name, "field": field(ref), "type": "Categorical", "howCreated": "User",
        "filter": {"Version": 2, "From": [{"Name": "t", "Entity": ref.table, "Type": 0}],
                   "Where": [{"Condition": {"Not": {"Expression": {"In": {
                       "Expressions": [field(ref, "t")], "Values": [[{"Literal": {"Value": "null"}}]]}}}}}]},
    }


def f_between(name: str, ref: Ref, low: str, high: str) -> dict:
    return {
        "name": name, "field": field(ref), "type": "Advanced", "howCreated": "User",
        "filter": {"Version": 2, "From": [{"Name": "t", "Entity": ref.table, "Type": 0}],
                   "Where": [{"Condition": {"Between": {"Expression": field(ref, "t"),
                                                        "LowerBound": {"Literal": {"Value": low}},
                                                        "UpperBound": {"Literal": {"Value": high}}}}}]},
    }


def f_measure_equals(name: str, measure: str, value: str) -> dict:
    ref = m(measure)
    return {
        "name": name, "field": field(ref), "type": "Advanced", "howCreated": "User",
        "filter": {"Version": 2, "From": [{"Name": "t", "Entity": MEASURES, "Type": 0}],
                   "Where": [{"Condition": {"Comparison": {"ComparisonKind": 0, "Left": field(ref, "t"),
                                                           "Right": {"Literal": {"Value": value}}}}}]},
    }


def f_top_n(name: str, ref: Ref, order_by: Ref, count: int) -> dict:
    """Filtro Top N de visual: los N valores de la columna con mayor order_by."""
    sub_from = [{"Name": "t", "Entity": ref.table, "Type": 0}]
    if order_by.table != ref.table:
        sub_from.append({"Name": "o", "Entity": order_by.table, "Type": 0})
    order_alias = "t" if order_by.table == ref.table else "o"
    return {
        "name": name, "field": field(ref), "type": "TopN", "howCreated": "User",
        "filter": {
            "Version": 2,
            "From": [
                {"Name": "subquery", "Type": 2, "Expression": {"Subquery": {"Query": {
                    "Version": 2, "From": sub_from,
                    "Select": [{**field(ref, "t"), "Name": "field"}],
                    "OrderBy": [{"Direction": 2, "Expression": field(order_by, order_alias)}],
                    "Top": count,
                }}}},
                {"Name": "t", "Entity": ref.table, "Type": 0},
            ],
            "Where": [{"Condition": {"In": {"Expressions": [field(ref, "t")], "Table": {"SourceRef": {"Source": "subquery"}}}}}],
        },
    }


def trend_filter(name: str = "f_trend") -> dict:
    """Filtro de visual de las tendencias (D1): solo enero de 2017 – agosto de 2018."""
    return f_in(name, c("dim_date", "is_in_trend_period"), ["1L"])


# ---------------------------------------------------------------------------
# Contenedores y formato común
# ---------------------------------------------------------------------------
def padding(top=6, bottom=6, left=10, right=10) -> list:
    return [{"properties": {"top": lit(f"{top}D"), "bottom": lit(f"{bottom}D"),
                            "left": lit(f"{left}D"), "right": lit(f"{right}D")}}]


def vco(title: str | None = None, subtitle: str | None = None, subtitle_measure: str | None = None,
        alt: str | None = None, background: bool = True, border: bool = True, tooltips: bool = True,
        title_size: int = 11, title_color: str = NAVY, pad: list | None = None) -> dict:
    """Objetos de contenedor: título, subtítulo (estático o desde una medida de texto), texto
    alternativo, fondo, borde y relleno (se declara siempre: cualquier objeto de contenedor
    anula el relleno heredado del tema)."""
    objects: dict = {
        "title": [{"properties": {"show": lit(b(title is not None)),
                                  **({"text": lit(txt(title)), "fontSize": lit(f"{title_size}D"),
                                      "fontColor": color(title_color)} if title else {})}}],
        "padding": pad if pad is not None else padding(),
    }
    if subtitle or subtitle_measure:
        text_value = lit(txt(subtitle)) if subtitle else {"expr": field(m(subtitle_measure))}
        objects["subTitle"] = [{"properties": {"show": lit("true"), "text": text_value,
                                               "fontSize": lit("8D"), "fontColor": color(GREY)}}]
    else:
        objects["subTitle"] = [{"properties": {"show": lit("false")}}]
    if alt:
        objects["general"] = [{"properties": {"altText": lit(txt(alt))}}]
    if not background:
        objects["background"] = [{"properties": {"show": lit("false")}}]
    if not border:
        objects["border"] = [{"properties": {"show": lit("false")}}]
    if tooltips:
        objects["visualTooltip"] = [{"properties": {"show": lit("true")}}]
    return objects


@dataclass
class Visual:
    name: str
    x: int
    y: int
    w: int
    h: int
    body: dict
    filters: list = dc_field(default_factory=list)
    z: int = 1000
    full_period: bool = False   # visuales de marts: no responden a segmentadores

    def to_json(self, tab_order: int) -> dict:
        container = {
            "$schema": VISUAL_SCHEMA,
            "name": self.name,
            "position": {"x": self.x, "y": self.y, "z": self.z, "width": self.w, "height": self.h, "tabOrder": tab_order},
            "visual": self.body,
        }
        if self.filters:
            container["filterConfig"] = {"filters": self.filters}
        return container


def chart(name, pos, visual_type, roles, title, alt, subtitle=None, objects=None, filters=None,
          sort=None, full_period=False, z=1000) -> Visual:
    body = {
        "visualType": visual_type,
        "query": {"queryState": {role: {"projections": projections} for role, projections in roles.items() if projections}},
        "objects": objects or {},
        "visualContainerObjects": vco(title=title, subtitle=subtitle, alt=alt),
        "drillFilterOtherVisuals": True,
    }
    if sort:
        body["query"]["sortDefinition"] = {
            "sort": [{"field": field(ref), "direction": direction} for ref, direction in sort],
            "isDefaultSort": True,
        }
    return Visual(name, *pos, body, filters or [], z, full_period)


def series_color(ref: Ref, hex_code: str) -> dict:
    return {"properties": {"fill": color(hex_code)}, "selector": {"metadata": query_ref(ref)}}


def category_color(ref: Ref, value_literal: str, hex_code: str) -> dict:
    return {"properties": {"fill": color(hex_code)},
            "selector": {"data": [{"scopeId": {"Comparison": {"ComparisonKind": 0, "Left": field(ref),
                                                              "Right": {"Literal": {"Value": value_literal}}}}}]}}


def line_style(ref: Ref, style: str = "solid", width: int = 2, marker: bool = False) -> dict:
    return {"properties": {"lineStyle": lit(txt(style)), "strokeWidth": lit(f"{width}D"), "showMarker": lit(b(marker))},
            "selector": {"metadata": query_ref(ref)}}


def axes(category_title: str | None = None, value_title: str | None = None, value_show: bool = True,
         y2_title: str | None = None, label_precision: int | None = None, scalar: bool = False,
         months: bool = False, category_margin: int | None = None) -> dict:
    """Ejes sin títulos por defecto (las unidades van en el título del visual). Con months=True
    se reduce el ancho mínimo de categoría para que los 20 meses quepan sin barra de desplazamiento."""
    objects = {
        "categoryAxis": [{"properties": {"showAxisTitle": lit(b(category_title is not None)),
                                         "fontSize": lit("8D"), "titleFontSize": lit("9D"),
                                         **({"titleText": lit(txt(category_title))} if category_title else {}),
                                         **({"axisType": lit(txt("Scalar"))} if scalar else {}),
                                         **({"preferredCategoryWidth": lit("12D")} if months else {}),
                                         **({"maxMarginFactor": lit(f"{category_margin}L")} if category_margin else {})}}],
        "valueAxis": [{"properties": {"show": lit(b(value_show)), "showAxisTitle": lit(b(value_title is not None)),
                                      "fontSize": lit("8D"), "titleFontSize": lit("9D"),
                                      # Valores completos: los sufijos de unidades dependen del idioma de Desktop
                                      "labelDisplayUnits": lit("1D"), "secLabelDisplayUnits": lit("1D"),
                                      **({"titleText": lit(txt(value_title))} if value_title else {}),
                                      **({"secShowAxisTitle": lit("true"), "secTitleText": lit(txt(y2_title))} if y2_title else {}),
                                      **({"labelPrecision": lit(f"{label_precision}L")} if label_precision is not None else {})}}],
    }
    return objects


def legend(show: bool = True, position: str = "Top") -> dict:
    return {"legend": [{"properties": {"show": lit(b(show)), "position": lit(txt(position)),
                                       "fontSize": lit("8D"), "showTitle": lit("false")}}]}


def data_labels(show: bool = True, precision: int | None = None, size: int = 8, units: str = "1D",
                style: str | None = None) -> dict:
    """Etiquetas de datos. units "1D" = valor completo (sin abreviar en miles)."""
    return {"labels": [{"properties": {"show": lit(b(show)), "fontSize": lit(f"{size}D"),
                                       "labelDisplayUnits": lit(units),
                                       **({"labelStyle": lit(txt(style))} if style else {}),
                                       **({"labelPrecision": lit(f"{precision}L")} if precision is not None else {})}}]}


def table_style(totals: bool = False) -> dict:
    """Tablas compactas: fuente de 8 pt, encabezados con ajuste de línea y sin fila de totales."""
    return {"columnHeaders": [{"properties": {"fontSize": lit("8D"), "wordWrap": lit("true"),
                                              "autoSizeColumnWidth": lit("true")}}],
            "values": [{"properties": {"fontSize": lit("8D")}}],
            "total": [{"properties": {"totals": lit(b(totals))}}]}


def merge(*parts: dict) -> dict:
    result: dict = {}
    for part in parts:
        for key, value in part.items():
            result.setdefault(key, []).extend(value)
    return result


# ---------------------------------------------------------------------------
# Elementos comunes de página
# ---------------------------------------------------------------------------
def textbox(name, pos, text_value, size=9, color_hex=GREY, bold=False, title_measure=None, z=500) -> Visual:
    """Cuadro de texto estático. Con title_measure muestra además el texto de una medida
    como título del contenedor (subtítulo dinámico de cabecera)."""
    paragraphs = [{"textRuns": [{"value": text_value, "textStyle": {
        "fontFamily": "Segoe UI Semibold" if bold else "Segoe UI", "fontSize": f"{size}pt", "color": color_hex}}],
        "horizontalTextAlignment": "left"}] if text_value else []
    objects = {
        "padding": padding(0, 0, 0, 0),
        "background": [{"properties": {"show": lit("false")}}],
        "border": [{"properties": {"show": lit("false")}}],
        "title": [{"properties": {"show": lit(b(title_measure is not None)),
                                  **({"text": {"expr": field(m(title_measure))}, "fontSize": lit(f"{size}D"),
                                      "fontColor": color(color_hex), "fontFamily": lit(txt("Segoe UI"))} if title_measure else {})}}],
        "subTitle": [{"properties": {"show": lit("false")}}],
        "visualHeader": [{"properties": {"show": lit("false")}}],
    }
    body = {"visualType": "textbox", "objects": {"general": [{"properties": {"paragraphs": paragraphs}}]} if paragraphs else {},
            "visualContainerObjects": objects}
    return Visual(name, *pos, body, z=z)


def slicer(name, pos, ref: Ref, header: str, group: str | None, single=False, preselect: list[str] | None = None,
           search=False, alt="") -> Visual:
    general: dict = {"properties": {}}
    if search:
        general["properties"]["selfFilterEnabled"] = lit("true")
    if preselect:
        general["properties"]["filter"] = {"filter": {
            "Version": 2, "From": [{"Name": "t", "Entity": ref.table, "Type": 0}],
            "Where": [{"Condition": {"In": {"Expressions": [field(ref, "t")],
                                            "Values": [[{"Literal": {"Value": v}}] for v in preselect]}}}]}}
    objects = {
        "data": [{"properties": {"mode": lit(txt("Dropdown"))}}],
        "header": [{"properties": {"show": lit("true"), "text": lit(txt(header)), "fontSize": lit("8D")}}],
        "items": [{"properties": {"fontSize": lit("9D")}}],
        "selection": [{"properties": {"singleSelect": lit(b(single)), "strictSingleSelect": lit("false"),
                                      "selectAllCheckboxEnabled": lit(b(not single))}}],
    }
    if general["properties"]:
        objects["general"] = [general]
    body = {
        "visualType": "slicer",
        "query": {"queryState": {"Values": {"projections": [proj(ref)]}}},
        "objects": objects,
        "visualContainerObjects": {
            "title": [{"properties": {"show": lit("false")}}],
            "subTitle": [{"properties": {"show": lit("false")}}],
            "padding": padding(2, 2, 8, 8),
            "general": [{"properties": {"altText": lit(txt(alt or f"Slicer: {header}"))}}],
        },
    }
    if group:
        body["syncGroup"] = {"groupName": group, "fieldChanges": True, "filterChanges": True}
    return Visual(name, *pos, body, z=2000)


def kpi(name, x, measure, title, caption=None, subtitle_measure=None, tooltips=(), value_color=NAVY,
        y=64, w=200, h=96, value_size=20, alt=None, long_currency=False) -> Visual:
    """Tarjeta KPI (cardVisual): título del contenedor arriba, valor y etiqueta descriptiva.
    subtitle_measure muestra una medida de texto (p. ej. el intervalo de confianza) bajo el título.
    Los valores se muestran siempre completos, sin unidades abreviadas: el sufijo de millones o
    miles ("mill.", "M") depende del idioma de Power BI Desktop y no de la configuración regional
    del informe. long_currency=True reduce la fuente para importes de millones (R$ 15,373,120.01)."""
    if long_currency:
        value_size = min(value_size, 16)
    value_props = {"fontSize": lit(f"{value_size}D"), "fontColor": color(value_color),
                   "displayUnits": lit("1D"), "labelDisplayUnits": lit("1D")}
    objects = {
        "value": [{"properties": value_props, "selector": {"id": "default"}}],
        "label": [{"properties": {"show": lit(b(caption is not None)),
                                  **({"text": lit(txt(caption)), "fontSize": lit("8D")} if caption else {})},
                   "selector": {"id": "default"}}],
        "outline": [{"properties": {"show": lit("false")}, "selector": {"id": "default"}}],
        "padding": [{"properties": {"paddingUniform": lit("2D")}, "selector": {"id": "default"}}],
        "layout": [{"properties": {"paddingUniform": lit("0D")}, "selector": {"id": "default"}}],
    }
    roles = {"Data": [proj(m(measure))]}
    if tooltips:
        # La tarjeta formatea los campos de su tooltip con el idioma de la interfaz de Desktop
        # ("89.853" en español). Se usan las medidas de texto "Tooltip <medida>" (display_measures.dax),
        # ya formateadas en en-US, con el nombre de la medida original como etiqueta.
        roles["Tooltips"] = [proj(m(f"Tooltip {t}"), t) for t in tooltips]
    body = {
        "visualType": "cardVisual",
        "query": {"queryState": {role: {"projections": p} for role, p in roles.items()}},
        "objects": objects,
        "visualContainerObjects": vco(title=title, subtitle_measure=subtitle_measure, title_size=10,
                                      title_color=GREY, pad=padding(6, 4, 12, 8),
                                      alt=alt or f"KPI card: {title}"),
    }
    return Visual(name, x, y, w, h, body, z=1500)


KPI_X = [16, 226, 436, 646, 856, 1066]


def header(prefix: str, title: str, footnote: str) -> list[Visual]:
    """Bandas fijas: título, subtítulo de periodo, 3 segmentadores sincronizados y nota al pie."""
    return [
        textbox(f"{prefix}_title", (16, 4, 600, 36), title, size=18, color_hex=NAVY, bold=True),
        textbox(f"{prefix}_period", (16, 40, 600, 20), "", size=9, title_measure="Label Purchase Period"),
        slicer(f"{prefix}_slicer_period", (640, 6, 200, 52), c("dim_date", "analysis_period"), "Analysis Period",
               "sync_analysis_period", single=True, preselect=[txt(TREND_LABEL)]),
        slicer(f"{prefix}_slicer_month", (852, 6, 200, 52), c("dim_date", "year_month"), "Year-Month", "sync_year_month"),
        slicer(f"{prefix}_slicer_state", (1064, 6, 200, 52), c("fact_orders", "customer_state"), "Customer State",
               "sync_customer_state", search=True),
        textbox(f"{prefix}_footnote", (16, 694, 1250, 22), footnote, size=8),
    ]


@dataclass
class Page:
    name: str
    display_name: str
    visuals: list[Visual]

    def interactions(self) -> list[dict]:
        """Visuales de periodo completo: ninguna interacción desde los demás visuales de la página
        (segmentadores incluidos), para que no aparenten responder a filtros que no les afectan."""
        result = []
        for target in (v for v in self.visuals if v.full_period):
            for source in self.visuals:
                if source is target or source.body.get("visualType") == "textbox":
                    continue
                result.append({"source": source.name, "target": target.name, "type": "NoFilter"})
        return result

    def page_json(self) -> dict:
        page = {
            "$schema": PAGE_SCHEMA, "name": self.name, "displayName": self.display_name,
            "displayOption": "FitToPage", "height": 720, "width": 1280,
            "objects": {"background": [{"properties": {"color": color("#F4F6F9"), "transparency": lit("0D")}}]},
        }
        interactions = self.interactions()
        if interactions:
            page["visualInteractions"] = interactions
        return page


# ---------------------------------------------------------------------------
# Página 1 · Executive Overview
# ---------------------------------------------------------------------------
def page_executive() -> Page:
    p = "p1"
    month = c("dim_date", "year_month")
    v = header(p, "Executive Overview",
               "Revenue = delivered orders (price + freight). On-time rate = population G′ (delivered orders excluding "
               "delivery-date inconsistencies). Reviews = latest review per order. Trend charts: Jan 2017 – Aug 2018.")
    v += [
        kpi(f"{p}_kpi_gsv", KPI_X[0], "Gross Sales Value", "Gross Sales Value", caption="Product + freight, delivered",
            tooltips=("Product Revenue", "Freight Revenue"), long_currency=True),
        kpi(f"{p}_kpi_orders", KPI_X[1], "Delivered Orders", "Delivered Orders", caption="Orders with status delivered",
            tooltips=("Total Orders", "Delivered Orders Share")),
        kpi(f"{p}_kpi_aov", KPI_X[2], "Total AOV", "Average Order Value", caption="GSV per delivered order",
            tooltips=("Product AOV",)),
        kpi(f"{p}_kpi_customers", KPI_X[3], "Unique Customers", "Unique Customers", caption="With a delivered order"),
        kpi(f"{p}_kpi_ontime", KPI_X[4], "On-Time Delivery Rate", "On-Time Delivery Rate",
            subtitle_measure="Label On-Time Delivery Rate CI", value_color=GREEN,
            tooltips=("On-Time Deliveries (G')", "Deliveries (G')")),
        kpi(f"{p}_kpi_review", KPI_X[5], "Avg Review Score", "Avg Review Score", caption="Latest review, 1–5 scale",
            tooltips=("Reviews (Latest)",)),
        chart(f"{p}_monthly_gsv", (16, 172, 820, 300), "lineClusteredColumnComboChart",
              {"Category": [proj(month, "Month")], "Y": [proj(m("Gross Sales Value"), "Gross Sales Value (R$)")],
               "Y2": [proj(m("GSV 3M Moving Average"), "3-month moving average (R$)")],
               "Tooltips": [proj(m("Delivered Orders")), proj(m("Total AOV")), proj(m("GSV MoM Growth"))]},
              "Monthly Gross Sales Value (R$)",
              "Monthly gross sales value with its 3-month moving average, January 2017 to August 2018.",
              objects=merge(axes(), legend(),
                            {"dataPoint": [series_color(m("Gross Sales Value"), NAVY), series_color(m("GSV 3M Moving Average"), AMBER)],
                             "lineStyles": [line_style(m("GSV 3M Moving Average"), width=3)]}),
              filters=[trend_filter()], sort=[(month, "Ascending")]),
    ]
    # 1.2 Comparación enero-agosto: panel con cinco tarjetas
    v.append(textbox(f"{p}_yoy_panel", (848, 172, 418, 300), "", z=900))
    panel = v[-1]
    panel.body["visualContainerObjects"] = vco(title="Jan–Aug 2018 vs Jan–Aug 2017",
                                               subtitle="Comparable periods; ignores date slicers",
                                               alt="Comparison of January to August 2018 against January to August 2017.",
                                               tooltips=False)
    small = dict(h=74, value_size=16)
    v += [
        kpi(f"{p}_yoy_gsv2017", 860, "GSV Jan-Aug 2017", "GSV Jan–Aug 2017", value_color=BLUE, w=196,
            y=228, long_currency=True, **small),
        kpi(f"{p}_yoy_gsv2018", 1060, "GSV Jan-Aug 2018", "GSV Jan–Aug 2018", w=196, y=228, long_currency=True, **small),
        kpi(f"{p}_yoy_growth", 860, "GSV YoY Growth Jan-Aug", "GSV growth (2018 vs 2017)", value_color=GREEN,
            w=396, y=308, h=74, value_size=20),
        kpi(f"{p}_yoy_orders", 860, "Orders YoY Growth Jan-Aug", "Orders growth (all statuses)",
            value_color=GREEN, w=196, y=388, **small),
        kpi(f"{p}_yoy_delivered", 1060, "Delivered Orders YoY Growth Jan-Aug", "Delivered orders growth",
            value_color=GREEN, w=196, y=388, **small),
    ]
    status = c("fact_orders", "status_group")
    v += [
        chart(f"{p}_order_outcome", (16, 484, 320, 204), "donutChart",
              {"Category": [proj(status, "Order outcome")], "Y": [proj(m("Total Orders"), "Orders")],
               "Tooltips": [proj(m("Orders Share by Status Group"), "Share of orders")]},
              "Order Outcome (all statuses)", "Share of orders by outcome: delivered, canceled or unavailable, in progress.",
              objects=merge(legend(False), data_labels(True, 1, style="Category, percent of total"),
                            {"dataPoint": [category_color(status, txt("Delivered"), GREEN),
                                           category_color(status, txt("Canceled or unavailable"), RED),
                                           category_color(status, txt("In progress or no delivery recorded"), LIGHT_GREY)]})),
        chart(f"{p}_revenue_mix", (348, 484, 312, 204), "hundredPercentStackedBarChart",
              {"Y": [proj(m("Product Revenue"), "Product revenue"), proj(m("Freight Revenue"), "Freight revenue")],
               "Tooltips": [proj(m("Freight Share of GSV"), "Freight share of GSV")]},
              "Revenue Composition (delivered orders)", "Split of gross sales value between product revenue and freight.",
              objects=merge(axes(value_show=False), legend(True, "Top"), data_labels(True, 1),
                            {"dataPoint": [series_color(m("Product Revenue"), NAVY), series_color(m("Freight Revenue"), LIGHT_BLUE)]})),
        chart(f"{p}_monthly_ontime", (672, 484, 594, 204), "lineChart",
              {"Category": [proj(month, "Month")], "Y": [proj(m("On-Time Delivery Rate"), "On-time delivery rate")],
               "Tooltips": [proj(m("On-Time Deliveries (G')")), proj(m("Deliveries (G')"))]},
              "Monthly On-Time Delivery Rate (population G′)", "Monthly on-time delivery rate, January 2017 to August 2018.",
              objects=merge(axes(label_precision=0, months=True), legend(False),
                            {"dataPoint": [series_color(m("On-Time Delivery Rate"), GREEN)],
                             "lineStyles": [line_style(m("On-Time Delivery Rate"), width=3, marker=True)]}),
              filters=[trend_filter()], sort=[(month, "Ascending")]),
    ]
    return Page("executive_overview", "Executive Overview", v)


# ---------------------------------------------------------------------------
# Página 2 · Sales & Orders
# ---------------------------------------------------------------------------
def page_sales() -> Page:
    p = "p2"
    month = c("dim_date", "year_month")
    v = header(p, "Sales & Orders",
               "Order counts include all statuses unless stated. Revenue and AOV use delivered orders only. "
               "MoM growth is shown only when both months are in the trend window (Jan 2017 – Aug 2018).")
    v += [
        kpi(f"{p}_kpi_orders", KPI_X[0], "Total Orders", "Total Orders", caption="All statuses"),
        kpi(f"{p}_kpi_delivered_share", KPI_X[1], "Delivered Orders Share", "Delivered Share",
            caption="Delivered / all orders", value_color=GREEN, tooltips=("Delivered Orders", "Total Orders")),
        kpi(f"{p}_kpi_product_revenue", KPI_X[2], "Product Revenue", "Product Revenue", caption="Item price, delivered",
            long_currency=True),
        kpi(f"{p}_kpi_freight_revenue", KPI_X[3], "Freight Revenue", "Freight Revenue", caption="Freight, delivered",
            value_color=BLUE, long_currency=True),
        kpi(f"{p}_kpi_product_aov", KPI_X[4], "Product AOV", "Product AOV", caption="Product revenue per order",
            tooltips=("Delivered Orders",)),
        kpi(f"{p}_kpi_items", KPI_X[5], "Items Sold", "Items Sold", caption="Items in delivered orders"),
        chart(f"{p}_monthly_orders", (16, 172, 820, 260), "lineClusteredColumnComboChart",
              {"Category": [proj(month, "Month")],
               "Y": [proj(m("Total Orders"), "Orders (all statuses)"), proj(m("Delivered Orders"), "Delivered orders")],
               "Y2": [proj(m("GSV MoM Growth"), "GSV growth vs previous month")],
               "Tooltips": [proj(m("Canceled or Unavailable Orders")), proj(m("GSV Previous Month"))]},
              "Monthly Orders and GSV Growth (MoM %)",
              "Monthly orders and delivered orders with month-over-month growth of gross sales value.",
              objects=merge(axes(), legend(),
                            {"dataPoint": [series_color(m("Total Orders"), LIGHT_BLUE), series_color(m("Delivered Orders"), NAVY),
                                           series_color(m("GSV MoM Growth"), AMBER)],
                             "lineStyles": [line_style(m("GSV MoM Growth"), width=2, marker=True)]}),
              filters=[trend_filter()], sort=[(month, "Ascending")]),
        chart(f"{p}_orders_status", (848, 172, 418, 260), "clusteredBarChart",
              {"Category": [proj(c("fact_orders", "order_status"), "Order status")], "Y": [proj(m("Total Orders"), "Orders")],
               "Tooltips": [proj(m("Orders Share by Status Group"), "Share of orders in its group")]},
              "Orders by Status (all statuses)", "Number of orders by order status; delivered orders dominate.",
              objects=merge(axes(value_show=False), data_labels(True),
                            {"dataPoint": [{"properties": {"fill": color(NAVY)}}]}),
              sort=[(m("Total Orders"), "Descending")]),
        chart(f"{p}_value_bands", (16, 444, 344, 244), "clusteredColumnChart",
              {"Category": [proj(c("order_value_bands", "order_value_band"), "Order value band (R$)")],
               "Y": [proj(m("Delivered Orders in Value Band"), "Delivered orders")],
               "Tooltips": [proj(m("GSV in Value Band"), "Gross sales value (R$)")]},
              "Order Value Distribution (R$ per order)",
              "Delivered orders by band of gross sales value per order; most orders are below R$ 200.",
              subtitle="Bands of gross sales value per delivered order",
              objects=merge(axes(value_show=False), data_labels(True),
                            {"dataPoint": [{"properties": {"fill": color(NAVY)}}]}),
              sort=[(c("order_value_bands", "order_value_band"), "Ascending")]),
        chart(f"{p}_items_per_order", (372, 444, 296, 244), "clusteredColumnChart",
              {"Category": [proj(c("fact_orders", "items_group"), "Items per order")],
               "Y": [proj(m("Delivered Orders"), "Delivered orders")],
               "Tooltips": [proj(m("Gross Sales Value")), proj(m("Total AOV"))]},
              "Items per Order (delivered orders)", "Delivered orders by number of items; most orders contain one item.",
              objects=merge(axes(value_show=False), data_labels(True),
                            {"dataPoint": [{"properties": {"fill": color(BLUE)}}]}),
              filters=[f_not_blank("f_items_not_blank", c("fact_orders", "items_group"))],
              sort=[(c("fact_orders", "items_group"), "Ascending")]),
        chart(f"{p}_monthly_aov", (680, 444, 586, 244), "lineChart",
              {"Category": [proj(month, "Month")],
               "Y": [proj(m("Total AOV"), "Total AOV (R$)"), proj(m("Product AOV"), "Product AOV (R$)")],
               "Tooltips": [proj(m("Delivered Orders"))]},
              "Monthly Average Order Value (R$)", "Monthly total and product average order value of delivered orders.",
              objects=merge(axes(months=True), legend(),
                            {"dataPoint": [series_color(m("Total AOV"), NAVY), series_color(m("Product AOV"), LIGHT_BLUE)],
                             "lineStyles": [line_style(m("Total AOV"), width=3), line_style(m("Product AOV"), width=2)]}),
              filters=[trend_filter()], sort=[(month, "Ascending")]),
    ]
    return Page("sales_orders", "Sales & Orders", v)


# ---------------------------------------------------------------------------
# Página 3 · Customer Analytics
# ---------------------------------------------------------------------------
def cohort_filters(prefix: str) -> list[dict]:
    return [f_in(f"{prefix}_cohort_trend", c("mart_cohort_retention", "is_cohort_in_trend_period"), ["1L"]),
            f_between(f"{prefix}_months_1_12", c("mart_cohort_retention", "months_since_first_purchase"), "1L", "12L")]


def page_customers() -> Page:
    p = "p3"
    month = c("dim_date", "year_month")
    k = c("mart_cohort_retention", "months_since_first_purchase")
    v = header(p, "Customer Analytics",
               "Customer = unique person (customer_unique_id). Repeat = 2+ delivered orders. Historical KPIs ignore slicers. "
               "Cohort = month of first delivered order; same-month repeats stay in month 0. "
               "By state: a customer with orders in two states counts in both.")
    v += [
        kpi(f"{p}_kpi_customers", KPI_X[0], "Unique Customers", "Unique Customers", caption="Selected period"),
        kpi(f"{p}_kpi_new", KPI_X[1], "New Customers", "New Customers", caption="Selected period",
            tooltips=("Active Customers (Monthly Sum)",)),
        kpi(f"{p}_kpi_repeat", KPI_X[2], "Repeat Customer Rate (Selected Period)", "Repeat Customer Rate",
            caption="Selected period", tooltips=("Repeat Customers (Selected Period)", "Unique Customers")),
        kpi(f"{p}_kpi_hist_repeat", KPI_X[3], "Historical Repeat Customer Rate", "Historical Repeat Rate",
            caption="Historical (all periods)", value_color=BLUE,
            tooltips=("Historical Repeat Customers", "Historical Customers with Delivered Orders")),
        kpi(f"{p}_kpi_same_day", KPI_X[4], "Historical Same-Day Repeat Share", "Same-Day Repeats",
            caption="Historical: share of repeat customers", value_color=BLUE,
            tooltips=("Historical Same-Day Repeat Customers", "Historical Other-Day Repeat Customers")),
        kpi(f"{p}_kpi_gsv_customer", KPI_X[5], "GSV per Customer", "GSV per Customer", caption="Selected period"),
        chart(f"{p}_new_returning", (16, 172, 620, 226), "lineStackedColumnComboChart",
              {"Category": [proj(month, "Month")],
               "Y": [proj(m("New Customers"), "New customers"), proj(m("Returning Customers"), "Returning customers")],
               "Y2": [proj(m("Returning Customers Share"), "Returning share")],
               "Tooltips": [proj(m("Active Customers (Monthly Sum)"), "Active customers")]},
              "New vs Returning Customers (monthly)",
              "Monthly active customers split into new and returning, with the returning share.",
              objects=merge(axes(), legend(),
                            {"dataPoint": [series_color(m("New Customers"), NAVY), series_color(m("Returning Customers"), AMBER),
                                           series_color(m("Returning Customers Share"), RED)],
                             "lineStyles": [line_style(m("Returning Customers Share"), width=2, marker=True)]}),
              filters=[trend_filter()], sort=[(month, "Ascending")]),
        chart(f"{p}_retention_curve", (648, 172, 618, 226), "lineChart",
              {"Category": [proj(k, "Months since first purchase")], "Y": [proj(m("Cohort Retention"), "Retention")],
               "Tooltips": [proj(m("Cohort Customers"), "Customers in cohorts")]},
              "Retention Curve (Full period)",
              "Share of customers active again in each month after their first purchase, weighted by customers.",
              subtitle="Weighted by customers; only cohorts that can observe each month. Not affected by slicers",
              objects=merge(axes(category_title="Months since first purchase"), legend(False),
                            {"dataPoint": [series_color(m("Cohort Retention"), NAVY)],
                             "lineStyles": [line_style(m("Cohort Retention"), width=3, marker=True)]}),
              filters=cohort_filters("f_curve"), sort=[(k, "Ascending")], full_period=True),
        chart(f"{p}_cohort_matrix", (16, 410, 820, 278), "pivotTable",
              {"Rows": [proj(c("mart_cohort_retention", "cohort_month"), "Cohort (first purchase)")],
               "Columns": [proj(k, "Months since first purchase")],
               "Values": [proj(m("Cohort Retention"), "Retention")]},
              "Cohort Retention Matrix (Full period)",
              "Retention by cohort month and months since first purchase; darker cells mean higher retention.",
              subtitle="Empty cells are months a cohort cannot observe yet. Not affected by slicers",
              objects={
                  "values": [{"properties": {"backColor": {"solid": {"color": {"expr": {"FillRule": {
                      "Input": field(m("Cohort Retention")),
                      "FillRule": {"linearGradient2": {"min": {"color": {"Literal": {"Value": txt("#EEF3F8")}}},
                                                       "max": {"color": {"Literal": {"Value": txt("#3A7CA5")}}},
                                                       "nullColoringStrategy": {"strategy": {"Literal": {"Value": txt("noColor")}}}}}}}}}}},
                              "selector": {"data": [{"dataViewWildcard": {"matchingOption": 1}}], "metadata": query_ref(m("Cohort Retention"))}}],
                  "subTotals": [{"properties": {"rowSubtotals": lit("false"), "columnSubtotals": lit("false")}}],
                  "columnHeaders": [{"properties": {"fontSize": lit("8D")}}],
                  "rowHeaders": [{"properties": {"fontSize": lit("8D")}}],
                  "valuesFormatting": [],
              },
              filters=cohort_filters("f_matrix"), full_period=True),
        chart(f"{p}_customers_state", (848, 410, 418, 278), "clusteredBarChart",
              {"Category": [proj(c("fact_orders", "customer_state"), "Customer state")],
               "Y": [proj(m("Unique Customers"), "Customers")],
               "Tooltips": [proj(m("Gross Sales Value"))]},
              "Customers by State (top 10, by order location)", "The ten customer states with most customers; São Paulo leads.",
              # La nota "a customer with orders in two states counts in both" va en la nota al pie de
              # la página: con subtítulo, el gráfico solo tenía alto para 8 de las 10 barras.
              objects=merge(axes(value_show=False), data_labels(True),
                            {"dataPoint": [{"properties": {"fill": color(NAVY)}}]}),
              filters=[f_top_n("f_top10_states", c("fact_orders", "customer_state"), m("Unique Customers"), 10)],
              sort=[(m("Unique Customers"), "Descending")]),
    ]
    # El objeto vacío no aporta nada: se elimina para no generar formato inválido
    v[-2].body["objects"].pop("valuesFormatting")
    return Page("customer_analytics", "Customer Analytics", v)


# ---------------------------------------------------------------------------
# Página 4 · Product & Seller Performance
# ---------------------------------------------------------------------------
def page_products() -> Page:
    p = "p4"
    category = c("dim_product", "category_label")
    seller = c("dim_seller", "seller_id")
    v = header(p, "Product & Seller Performance",
               "Revenue = price of delivered items. Seller punctuality/satisfaction: single-seller orders, 50+ orders / "
               "50+ reviews, Wilson 95% CI. Concentration: all sellers with sales. Ranks use cents; ties share position.")
    v += [
        kpi(f"{p}_kpi_revenue", KPI_X[0], "Product Revenue", "Product Revenue", caption="Item price, delivered",
            long_currency=True),
        kpi(f"{p}_kpi_items", KPI_X[1], "Items Sold", "Items Sold", caption="Items in delivered orders"),
        kpi(f"{p}_kpi_item_price", KPI_X[2], "Avg Item Price", "Avg Item Price", caption="Product revenue per item"),
        kpi(f"{p}_kpi_sellers", KPI_X[3], "Sellers with Sales", "Sellers with Sales", caption="Delivered items in context"),
        kpi(f"{p}_kpi_top10", KPI_X[4], "Top 10% Sellers Revenue Share", "Top 10% Sellers Share",
            subtitle_measure="Label Sellers to Reach 80%", value_color=AMBER,
            tooltips=("Sellers to Reach 80% Revenue Share", "Top 20% Sellers Revenue Share")),
        slicer(f"{p}_slicer_category", (1066, 64, 200, 96), category, "Category", None, search=True,
               alt="Category slicer: filters items and seller metrics on this page only"),
        chart(f"{p}_category_pareto", (16, 172, 620, 250), "lineClusteredColumnComboChart",
              {"Category": [proj(category, "Category")], "Y": [proj(m("Product Revenue"), "Product revenue (R$)")],
               "Y2": [proj(m("Category Cumulative Revenue Share (All Categories)"), "Cumulative revenue share (current filters)")],
               "Tooltips": [proj(m("Category Revenue Rank"), "Revenue rank"), proj(m("Items Sold")),
                            proj(m("Items Sold Share (All Categories)"), "Share of items sold (current filters)"),
                            proj(m("Delivered Orders (Item Context)"), "Delivered orders")]},
              "Category Revenue Pareto (top 20 categories)",
              "Product revenue of the 20 largest categories with the cumulative share of revenue across all "
              "categories in the current period, state and seller filters.",
              # Denominador: todas las categorías con ventas en el contexto (periodo, estado, vendedor);
              # 74 sin filtros. Con un vendedor seleccionado son solo sus categorías.
              subtitle="Cumulative share of revenue across all categories in the current period, state and seller filters",
              objects=merge(axes(category_margin=45), legend(),
                            {"dataPoint": [series_color(m("Product Revenue"), NAVY),
                                           series_color(m("Category Cumulative Revenue Share (All Categories)"), AMBER)],
                             "lineStyles": [line_style(m("Category Cumulative Revenue Share (All Categories)"), width=2, marker=True)]}),
              # Top 20 por Product Revenue. La línea usa la medida "(All Categories)", cuyo denominador
              # ignora los filtros de categoría: el filtro Top N no la reduce a las 20 visibles (INT-02).
              filters=[f_top_n("f_top20_categories", category, m("Product Revenue"), 20)],
              sort=[(m("Product Revenue"), "Descending")]),
        chart(f"{p}_seller_concentration", (648, 172, 618, 250), "lineChart",
              {"Category": [proj(c("mart_seller_performance", "revenue_rank"), "Seller revenue rank")],
               "Y": [proj(agg("mart_seller_performance", "cumulative_revenue_share_pct", 4), "Cumulative revenue share (%)")]},
              "Seller Revenue Concentration (Full period)",
              "Cumulative share of product revenue by seller rank; a small group of sellers concentrates most revenue.",
              subtitle="2,970 sellers with delivered sales; ties share rank and cumulative share. Not affected by slicers",
              objects=merge(axes(category_title="Seller revenue rank", value_title="Cumulative share (%)", scalar=True),
                            legend(False),
                            {"dataPoint": [series_color(agg("mart_seller_performance", "cumulative_revenue_share_pct", 4), NAVY)],
                             "lineStyles": [line_style(agg("mart_seller_performance", "cumulative_revenue_share_pct", 4), width=3)]}),
              sort=[(c("mart_seller_performance", "revenue_rank"), "Ascending")], full_period=True),
        chart(f"{p}_seller_scatter", (16, 434, 620, 254), "scatterChart",
              {"Category": [proj(seller, "Seller")], "X": [proj(m("Seller Delay Rate"), "Delay rate")],
               "Y": [proj(m("Seller Avg Review Score"), "Avg review score")], "Size": [proj(m("Product Revenue"), "Product revenue")],
               "Tooltips": [proj(m("Seller Deliveries (G', Single Seller)"), "Single-seller G′ orders"),
                            proj(m("Seller Delay Rate CI Low"), "Delay rate CI low"), proj(m("Seller Delay Rate CI High"), "Delay rate CI high"),
                            proj(m("Seller Reviews (Single Seller)"), "Reviews")]},
              "Seller Punctuality vs Satisfaction",
              "Each bubble is a seller: delay rate against average review score, sized by product revenue.",
              subtitle="Sellers with 50+ single-seller orders and 50+ reviews; descriptive association",
              objects=merge(axes(category_title="Delay rate (single-seller G′ orders)", value_title="Avg review score"),
                            {"dataPoint": [{"properties": {"fill": color(BLUE)}}]}),
              filters=[f_measure_equals("f_punctuality_threshold", "Seller Meets Punctuality Threshold", "1L"),
                       f_measure_equals("f_satisfaction_threshold", "Seller Meets Satisfaction Threshold", "1L")]),
    ]
    delay = m("Seller Delay Rate")
    table_columns = [
        (seller, "Seller"), (c("dim_seller", "seller_state"), "State"),
        # Opción B aprobada: puesto histórico entre los 2.970 vendedores (ignora todos los filtros).
        # [Seller Revenue Rank] no se usa aquí: con filtros de visual clasifica solo entre los visibles.
        (m("Historical Seller Revenue Rank"), "Revenue rank (all-time)"),
        (m("Seller Deliveries (G', Single Seller)"), "G′ orders"), (delay, "Delay rate"),
        (m("Seller Delay Rate CI Low"), "CI low"), (m("Seller Delay Rate CI High"), "CI high"),
        (m("Seller Median Delivery Days (E)"), "Median days"), (m("Seller Avg Review Score"), "Avg score"),
        (m("Seller Reviews (Single Seller)"), "Reviews"), (m("Product Revenue"), "Revenue (R$)"),
    ]
    v.append(chart(f"{p}_seller_table", (648, 434, 618, 254), "tableEx",
                   {"Values": [proj(ref, label) for ref, label in table_columns]},
                   "Top 15 Sellers by Delay Rate (50+ single-seller G′ orders)",
                   "The fifteen sellers with the highest delay rate among sellers with 50 or more single-seller orders.",
                   subtitle="Rank column = all-time product revenue position among 2,970 sellers (ignores slicers)",
                   objects={**table_style(), "columnFormatting": [{"properties": {"dataBars": {
                       "positiveColor": color("#F2B8C0"), "negativeColor": color(GREEN), "axisColor": color(LIGHT_GREY),
                       "reverseDirection": lit("false"), "hideText": lit("false")}}, "selector": {"metadata": query_ref(delay)}}]},
                   # Power BI calcula el Top N antes que un filtro de medida del mismo visual. Por eso el
                   # Top 15 se ordena por [Seller Delay Rate (Eligible Sellers)], en blanco para quien no
                   # llega a 50 pedidos: solo puede elegir vendedores elegibles. El filtro de umbral se
                   # mantiene como protección (INT-02 comprueba que son exactamente los 15 primeros).
                   filters=[f_measure_equals("f_table_threshold", "Seller Meets Punctuality Threshold", "1L"),
                            f_top_n("f_top15_eligible", seller, m("Seller Delay Rate (Eligible Sellers)"), 15)],
                   sort=[(delay, "Descending")]))
    return Page("product_seller", "Product & Seller Performance", v)


# ---------------------------------------------------------------------------
# Página 5 · Geography & Logistics
# ---------------------------------------------------------------------------
def page_logistics() -> Page:
    p = "p5"
    month = c("dim_date", "year_month")
    v = header(p, "Geography & Logistics",
               "Punctuality = population G′; durations = population E (valid deliveries up to 60 days). Lateness compares "
               "calendar days with the promised date. Route, scope and distance use single-seller orders and are descriptive "
               "associations, not causal effects.")
    v += [
        kpi(f"{p}_kpi_delay", KPI_X[0], "Delay Rate", "Delay Rate", subtitle_measure="Label Delay Rate CI", value_color=RED,
            tooltips=("Late Deliveries (G')", "Deliveries (G')")),
        kpi(f"{p}_kpi_ontime", KPI_X[1], "On-Time Delivery Rate", "On-Time Delivery Rate",
            subtitle_measure="Label On-Time Delivery Rate CI", value_color=GREEN,
            tooltips=("On-Time Deliveries (G')", "Deliveries (G')")),
        kpi(f"{p}_kpi_median", KPI_X[2], "Median Delivery Time (E)", "Median Delivery Time", caption="Days (population E)",
            tooltips=("Orders (E)",)),
        kpi(f"{p}_kpi_avg", KPI_X[3], "Avg Delivery Time (E)", "Avg Delivery Time", caption="Days (population E)"),
        kpi(f"{p}_kpi_promised", KPI_X[4], "Median Estimated Delivery Time (E)", "Median Promised Time",
            caption="Days (population E)", value_color=BLUE),
        kpi(f"{p}_kpi_deliveries", KPI_X[5], "Deliveries (G')", "Deliveries (G′)", caption="Punctuality base",
            tooltips=("Late Deliveries (G')", "Delay Rate (G Sensitivity)")),
        chart(f"{p}_monthly_delay", (16, 172, 620, 240), "lineChart",
              {"Category": [proj(month, "Month")],
               "Y": [proj(m("Delay Rate"), "Delay rate"), proj(m("Delay Rate CI Low"), "95% CI low"),
                     proj(m("Delay Rate CI High"), "95% CI high")],
               "Tooltips": [proj(m("Late Deliveries (G')")), proj(m("Deliveries (G')")), proj(m("Median Delivery Time (E)"))]},
              "Monthly Delay Rate with 95% CI (population G′)",
              "Monthly delay rate with its Wilson 95% confidence interval; peaks in Nov 2017 and Feb–Mar 2018.",
              objects=merge(axes(label_precision=0), legend(),
                            {"dataPoint": [series_color(m("Delay Rate"), RED), series_color(m("Delay Rate CI Low"), CI_GREY),
                                           series_color(m("Delay Rate CI High"), CI_GREY)],
                             "lineStyles": [line_style(m("Delay Rate"), width=3, marker=True),
                                            line_style(m("Delay Rate CI Low"), "dashed", 1),
                                            line_style(m("Delay Rate CI High"), "dashed", 1)]}),
              filters=[trend_filter()], sort=[(month, "Ascending")]),
        chart(f"{p}_delay_state", (648, 172, 618, 240), "clusteredBarChart",
              {"Category": [proj(c("fact_orders", "customer_state"), "Customer state")], "Y": [proj(m("Delay Rate"), "Delay rate")],
               "Tooltips": [proj(m("Deliveries (G')")), proj(m("Late Deliveries (G')")), proj(m("Median Delivery Time (E)"))]},
              "Delay Rate by Customer State (population G′)",
              "Delay rate by customer state in descending order; states with fewer than 150 deliveries are shown in grey.",
              subtitle="Grey bars: fewer than 150 deliveries (small sample)",
              objects=merge(axes(value_show=False), data_labels(True, 1),
                            {"dataPoint": [{"properties": {"fill": {"solid": {"color": {"expr": {"Conditional": {"Cases": [
                                {"Condition": {"Comparison": {"ComparisonKind": 3, "Left": field(m("Deliveries (G')")),
                                                              "Right": {"Literal": {"Value": "150L"}}}},
                                 "Value": {"Literal": {"Value": txt(LIGHT_GREY)}}},
                                {"Condition": {"Comparison": {"ComparisonKind": 2, "Left": field(m("Deliveries (G')")),
                                                              "Right": {"Literal": {"Value": "150L"}}}},
                                 "Value": {"Literal": {"Value": txt(RED)}}}]}}}}}},
                                "selector": {"data": [{"dataViewWildcard": {"matchingOption": 1}}]}}]}),
              sort=[(m("Delay Rate"), "Descending")]),
        chart(f"{p}_scope_table", (16, 424, 470, 118), "tableEx",
              {"Values": [proj(c("fact_orders", "shipping_scope"), "Scope"),
                          proj(m("Delivered Orders (Single Seller)"), "Orders"),
                          proj(m("Avg Order Freight (Single Seller)"), "Avg freight (R$)"),
                          proj(m("Deliveries (G', Single Seller)"), "G′ orders"),
                          proj(m("Delay Rate (Single Seller)"), "Delay rate"),
                          proj(m("Median Delivery Time (E)"), "Median days (E)")]},
              "Same-State vs Inter-State (single-seller orders)",
              "Freight, delay rate and delivery time for same-state and inter-state orders.",
              objects=table_style(),
              filters=[f_not_blank("f_scope_not_blank", c("fact_orders", "shipping_scope"))]),
        chart(f"{p}_population_table", (16, 550, 470, 138), "tableEx",
              {"Values": [proj(c("mart_logistics_populations", "population_order"), "#"),
                          proj(c("mart_logistics_populations", "population"), "Population"),
                          proj(c("mart_logistics_populations", "population_use"), "Use"),
                          proj(c("mart_logistics_populations", "late_orders"), "Late"),
                          proj(c("mart_logistics_populations", "delivered_orders"), "Deliveries"),
                          proj(c("mart_logistics_populations", "late_rate_pct"), "Late %"),
                          proj(c("mart_logistics_populations", "ci95_low_pct"), "CI low %"),
                          proj(c("mart_logistics_populations", "ci95_high_pct"), "CI high %")]},
              "Population Sensitivity (Full period · not affected by slicers)",
              "Delay rate under the four logistics populations; the main result uses population G prime.",
              objects=table_style(),
              sort=[(c("mart_logistics_populations", "population_order"), "Ascending")], full_period=True),
        chart(f"{p}_distance_band", (498, 424, 330, 246), "lineClusteredColumnComboChart",
              {"Category": [proj(c("fact_orders", "distance_band"), "Distance band")],
               "Y": [proj(m("Delay Rate (Single Seller)"), "Delay rate")],
               "Y2": [proj(m("Median Delivery Time (E)"), "Median delivery days (E)")],
               "Tooltips": [proj(m("Deliveries (G', Single Seller)")), proj(m("Late Deliveries (G', Single Seller)"))]},
              "Delay Rate by Distance Band (single-seller)",
              "Delay rate and median delivery time by seller-to-customer distance band.",
              objects=merge(axes(), legend(False),
                            {"dataPoint": [series_color(m("Delay Rate (Single Seller)"), RED),
                                           series_color(m("Median Delivery Time (E)"), NAVY)],
                             "lineStyles": [line_style(m("Median Delivery Time (E)"), width=2, marker=True)]}),
              filters=[f_not_blank("f_distance_not_blank", c("fact_orders", "distance_band"))],
              sort=[(c("fact_orders", "distance_band"), "Ascending")]),
    ]
    # La nota va en un cuadro aparte: dentro del visual, su filtro "distance_band no vacío"
    # excluiría justamente los pedidos sin distancia y la nota mostraría 0.
    v[-1].body["visualContainerObjects"]["subTitle"] = [{"properties": {
        "show": lit("true"), "text": lit(txt("Columns: delay rate (G′) · Line: median delivery days (E)")),
        "fontSize": lit("8D"), "fontColor": color(GREY)}}]
    v.append(textbox(f"{p}_no_distance_note", (502, 672, 326, 16), "", size=8,
                     title_measure="Label Orders without Distance", z=1600))
    routes = "mart_route_logistics"
    v.append(chart(f"{p}_top_routes", (840, 424, 426, 264), "tableEx",
                   {"Values": [proj(c(routes, "seller_state"), "Seller"), proj(c(routes, "customer_state"), "Customer"),
                               proj(c(routes, "delivered_orders"), "Orders"),
                               proj(c(routes, "mean_order_freight"), "Avg freight (R$)"),
                               proj(c(routes, "late_rate_pct_g_prime"), "Late % (G′)"),
                               proj(c(routes, "median_delivery_days_e"), "Median days (E)")]},
                   "Top Routes by Volume (Full period)",
                   "Ten seller-to-customer state routes with most delivered single-seller orders.",
                   subtitle="Single-seller orders. Not affected by slicers",
                   objects=table_style(),
                   filters=[f_top_n("f_top10_routes", c(routes, "route_label"), agg(routes, "delivered_orders", 0), 10)],
                   sort=[(c(routes, "delivered_orders"), "Descending")], full_period=True))
    return Page("geography_logistics", "Geography & Logistics", v)


# ---------------------------------------------------------------------------
# Página 6 · Payments & Customer Satisfaction
# ---------------------------------------------------------------------------
def page_payments() -> Page:
    p = "p6"
    month = c("dim_date", "year_month")
    score = c("fact_reviews", "review_score")
    v = header(p, "Payments & Customer Satisfaction",
               "Payment value describes how orders are paid and is never used as revenue. Satisfaction uses the latest "
               "review per order (all order statuses). Installment analysis excludes 2 records with invalid installments.")
    v += [
        kpi(f"{p}_kpi_payment_value", KPI_X[0], "Payment Value", "Payment Value", caption="Payments, not sales",
            value_color=BLUE, long_currency=True),
        kpi(f"{p}_kpi_installment_rate", KPI_X[1], "Installment Rate", "Installment Rate", caption="Card payments, 2+ installments",
            tooltips=("Installment Payments", "Card Payments (Valid Installments)")),
        kpi(f"{p}_kpi_avg_installments", KPI_X[2], "Avg Installments", "Avg Installments", caption="Credit card, valid installments"),
        kpi(f"{p}_kpi_reviews", KPI_X[3], "Reviews (Latest)", "Reviews", caption="Latest review per order"),
        kpi(f"{p}_kpi_score", KPI_X[4], "Avg Review Score", "Avg Review Score", caption="1–5 scale",
            tooltips=("Median Review Score",)),
        kpi(f"{p}_kpi_one_star", KPI_X[5], "1-Star Review Share", "1-Star Reviews", caption="Share of latest reviews",
            value_color=RED, tooltips=("5-Star Review Share",)),
        chart(f"{p}_payment_methods", (16, 172, 400, 250), "clusteredBarChart",
              {"Category": [proj(c("fact_payments", "payment_type"), "Payment method")],
               "Y": [proj(m("Payment Value Share"), "Share of payment value"), proj(m("Orders Using Method Share"), "Share of orders using it")],
               "Tooltips": [proj(m("Payment Records")), proj(m("Payment Value")), proj(m("Orders with Payments"))]},
              "Payment Methods", "Share of payment value and of orders by payment method; credit card dominates.",
              subtitle="An order using two methods counts in both",
              objects=merge(axes(value_show=False), legend(), data_labels(True, 1),
                            {"dataPoint": [series_color(m("Payment Value Share"), NAVY),
                                           series_color(m("Orders Using Method Share"), LIGHT_BLUE)]}),
              sort=[(m("Payment Value Share"), "Descending")]),
        chart(f"{p}_installments", (428, 172, 400, 250), "clusteredColumnChart",
              {"Category": [proj(c("fact_payments", "installments_group"), "Installments")],
               "Y": [proj(m("Card Payments Share"), "Share of card payments")],
               "Tooltips": [proj(m("Card Payments (Valid Installments)"), "Card payments")]},
              "Credit Card Installments", "Distribution of credit card payments by number of installments.",
              subtitle="Credit card payments with valid installments",
              objects=merge(axes(value_show=False), data_labels(True, 1),
                            {"dataPoint": [{"properties": {"fill": color(NAVY)}}]}),
              sort=[(c("fact_payments", "installments_group"), "Ascending")]),
        chart(f"{p}_score_distribution", (840, 172, 426, 250), "clusteredColumnChart",
              {"Category": [proj(score, "Review score")], "Y": [proj(m("Review Share"), "Share of reviews")],
               "Tooltips": [proj(m("Reviews (Latest)"), "Reviews")]},
              "Review Score Distribution", "Share of latest reviews by score from 1 to 5; most reviews give 5 stars.",
              subtitle="Latest review per order",
              objects=merge(axes(value_show=False), data_labels(True, 1),
                            {"dataPoint": [category_color(score, "1L", RED), category_color(score, "2L", "#E07A5F"),
                                           category_color(score, "3L", AMBER), category_color(score, "4L", "#6FB58A"),
                                           category_color(score, "5L", GREEN)]}),
              sort=[(score, "Ascending")]),
        chart(f"{p}_satisfaction_matrix", (16, 434, 620, 254), "pivotTable",
              {"Rows": [proj(c("fact_orders", "delivery_outcome"), "Delivery outcome"),
                        # Columna calculada de presentación: "Not applicable" donde promise_status_at_answer es nulo
                        proj(c("fact_orders", "promise_status_label"), "Promise status at answer")],
               "Columns": [proj(c("fact_orders", "review_timing"), "Review timing")],
               "Values": [proj(m("Avg Review Score"), "Avg score"), proj(m("Reviews (Latest)"), "Reviews")]},
              "Satisfaction by Delivery Outcome and Review Timing",
              "Average review score by delivery outcome and review timing; late deliveries score lower.",
              subtitle="Descriptive groups. For reviews answered before delivery, the final outcome was not yet known",
              objects={
                  # Una sola clave "values": la entrada sin selector (fuente) y la del formato condicional
                  "values": [{"properties": {"fontSize": lit("8D")}},
                             {"properties": {"backColor": {"solid": {"color": {"expr": {"FillRule": {
                      "Input": field(m("Avg Review Score")),
                      "FillRule": {"linearGradient3": {"min": {"color": {"Literal": {"Value": txt(RED)}}},
                                                       "mid": {"color": {"Literal": {"Value": txt("#F4E3B5")}}},
                                                       "max": {"color": {"Literal": {"Value": txt(GREEN)}}},
                                                       "nullColoringStrategy": {"strategy": {"Literal": {"Value": txt("noColor")}}}}}}}}}}},
                              "selector": {"data": [{"dataViewWildcard": {"matchingOption": 1}}], "metadata": query_ref(m("Avg Review Score"))}}],
                  "columnHeaders": [{"properties": {"fontSize": lit("8D"), "wordWrap": lit("true")}}],
                  "rowHeaders": [{"properties": {"fontSize": lit("8D")}}],
                  "subTotals": [{"properties": {"columnSubtotals": lit("false"), "rowSubtotals": lit("true")}}],
              }),
        chart(f"{p}_score_vs_delay", (648, 434, 618, 254), "lineChart",
              {"Category": [proj(month, "Month")], "Y": [proj(m("Avg Review Score"), "Avg review score")],
               "Y2": [proj(m("Delay Rate"), "Delay rate (G′)")],
               "Tooltips": [proj(m("Reviews (Latest)")), proj(m("Deliveries (G')"))]},
              "Monthly Review Score vs Delay Rate",
              "Monthly average review score against the monthly delay rate; months with more delays score lower.",
              subtitle="Temporal association, not causation",
              objects=merge(axes(months=True), legend(),
                            {"dataPoint": [series_color(m("Avg Review Score"), NAVY), series_color(m("Delay Rate"), RED)],
                             "lineStyles": [line_style(m("Avg Review Score"), width=3, marker=True),
                                            line_style(m("Delay Rate"), width=2)]}),
              filters=[trend_filter()], sort=[(month, "Ascending")]),
    ]
    return Page("payments_satisfaction", "Payments & Customer Satisfaction", v)


def build_pages() -> list[Page]:
    return [page_executive(), page_sales(), page_customers(), page_products(), page_logistics(), page_payments()]


def write_pages(definition_dir, write_json) -> list[dict]:
    """Escribe pages.json y cada página con sus visuales. Devuelve un resumen por página."""
    pages = build_pages()
    summary = []
    write_json(definition_dir / "pages" / "pages.json", {
        "$schema": "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/pagesMetadata/1.0.0/schema.json",
        "pageOrder": [page.name for page in pages], "activePageName": pages[0].name,
    })
    for page in pages:
        names = [visual.name for visual in page.visuals]
        if len(names) != len(set(names)):
            raise ValueError(f"Nombres de visual duplicados en {page.name}")
        page_dir = definition_dir / "pages" / page.name
        write_json(page_dir / "page.json", page.page_json())
        for order, visual in enumerate(page.visuals):
            write_json(page_dir / "visuals" / visual.name / "visual.json", visual.to_json(order * 100))
        summary.append({"page": page.name, "display_name": page.display_name, "visuals": len(page.visuals)})
    return summary


def collect_field_refs(node) -> list[tuple[str, str, str]]:
    """Referencias (tipo, tabla, propiedad) con Entity explícita en un JSON de visual."""
    found = []
    if isinstance(node, dict):
        for kind in ("Measure", "Column"):
            if kind in node and isinstance(node[kind], dict):
                source = node[kind].get("Expression", {}).get("SourceRef", {})
                if "Entity" in source:
                    found.append((kind, source["Entity"], node[kind]["Property"]))
        for value in node.values():
            found += collect_field_refs(value)
    elif isinstance(node, list):
        for value in node:
            found += collect_field_refs(value)
    return found


if __name__ == "__main__":
    print(json.dumps([p.page_json() for p in build_pages()], indent=1)[:2000])
