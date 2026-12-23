"""Genera el proyecto de Power BI (PBIP) del dashboard a partir de las fuentes de powerbi/.

Fuentes (únicas fuentes de verdad, versionadas):
    power_query/*.pq            consultas M (una por tabla) y parámetro ExportsFolder
    dax/measures.dax            102 medidas con "carpeta | formato | descripción"
    dax/validation_queries.dax  validaciones VAL-01 a VAL-11
    theme/olist_portfolio_theme.json

Salida (generada; no se edita a mano):
    olist_dashboard.pbip
    olist_dashboard.SemanticModel/   definition.pbism, definition/ (TMDL), DAXQueries/
    olist_dashboard.Report/          definition.pbir, definition/ (PBIR), StaticResources/
    dax/measure_catalog.md

El modelo se describe primero en TMSL (JSON) y se convierte a TMDL con el serializador
oficial que incluye Power BI Desktop (tools/convert_model.ps1), que además lo valida.

Uso (desde la raíz del repositorio):
    python powerbi/tools/build_pbip.py

Solo usa la biblioteca estándar de Python y no lee ni modifica ningún dato.
"""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import report_pages

# ---------------------------------------------------------------------------
# Rutas y nombres
# ---------------------------------------------------------------------------
POWERBI_DIR = Path(__file__).resolve().parents[1]
TOOLS_DIR = POWERBI_DIR / "tools"
PROJECT_NAME = "olist_dashboard"
SEMANTIC_DIR = POWERBI_DIR / f"{PROJECT_NAME}.SemanticModel"
REPORT_DIR = POWERBI_DIR / f"{PROJECT_NAME}.Report"
POWER_QUERY_DIR = POWERBI_DIR / "power_query"
MEASURES_FILE = POWERBI_DIR / "dax" / "measures.dax"
DISPLAY_MEASURES_FILE = POWERBI_DIR / "dax" / "display_measures.dax"
DISPLAY_FOLDER = "99 Display Labels"
VALIDATION_FILE = POWERBI_DIR / "dax" / "validation_queries.dax"
CATALOG_FILE = POWERBI_DIR / "dax" / "measure_catalog.md"
THEME_FILE = POWERBI_DIR / "theme" / "olist_portfolio_theme.json"
CONVERTER = TOOLS_DIR / "convert_model.ps1"

# Valor versionado del parámetro: tools/open_dashboard.ps1 lo sustituye en la sesión de
# Power BI Desktop por la ruta real (<repositorio>/data/analytics/exports), sin tocar archivos.
EXPORTS_FOLDER_PLACEHOLDER = r"C:\set-by-open_dashboard\data\analytics\exports"

SCHEMA_BASE = "https://developer.microsoft.com/json-schemas/fabric"
MEASURES_TABLE = "_Measures"
# 102 medidas aprobadas en la entrega 1 + 4 aprobadas en la revisión de la entrega 2
# (Pareto y cuota de artículos sobre todas las categorías, tasa de retraso de vendedores
# elegibles y ranking histórico de ingresos de vendedores)
EXPECTED_MEASURES = 106

# ---------------------------------------------------------------------------
# Inventario de tablas (17): 15 CSV + 1 tabla estática + 1 tabla de medidas
# ---------------------------------------------------------------------------
# archivo .pq -> (grupo de consultas, tabla oculta en la vista de informe)
QUERY_FILES = {
    "01_dim_date.pq": ("Dimensions", False),
    "02_dim_customer_person.pq": ("Dimensions", False),
    "03_dim_seller.pq": ("Dimensions", False),
    "04_dim_product.pq": ("Dimensions", False),
    "05_fact_orders.pq": ("Facts", False),
    "06_fact_order_items.pq": ("Facts", False),
    "07_fact_payments.pq": ("Facts", False),
    "08_fact_reviews.pq": ("Facts", False),
    "09_mart_cohort_retention.pq": ("Marts (full period)", False),
    "10_mart_route_logistics.pq": ("Marts (full period)", False),
    "11_mart_logistics_populations.pq": ("Marts (full period)", False),
    "12_mart_seller_performance.pq": ("Marts (full period)", False),
    "13_mart_monthly_kpis.pq": ("Validation marts", True),
    "14_mart_category_performance.pq": ("Validation marts", True),
    "15_mart_satisfaction_by_delivery.pq": ("Validation marts", True),
    "16_order_value_bands.pq": ("Auxiliary", False),
}
PARAMETER_FILE = "00_ExportsFolder.pq"
QUERY_GROUPS = ["Parameters", "Dimensions", "Facts", "Marts (full period)", "Validation marts", "Auxiliary"]

# Columnas técnicas ocultas en la vista de informe (model_setup.md, apartado de propiedades).
# Se siguen pudiendo usar en medidas y en visuales definidos en el proyecto.
HIDDEN_COLUMNS = {
    "fact_orders": [
        "customer_id", "customer_unique_id", "purchase_date_key", "customer_lat", "customer_lng",
        "is_late_delivery", "has_inconsistent_dates", "has_minor_date_inconsistency",
        "has_major_date_inconsistency", "has_status_inconsistency", "is_long_delivery",
        "is_logistically_valid", "rule_delivery_before_carrier", "rule_delivery_before_approval",
        "rule_delivery_before_purchase", "in_population_a", "in_population_g_prime",
        "in_population_g", "in_population_e",
    ],
    "fact_order_items": ["order_id", "product_id", "seller_id", "price", "freight_value"],
    "fact_payments": ["order_id", "payment_value"],
    "fact_reviews": ["order_id", "review_score"],
    "dim_seller": ["seller_lat", "seller_lng"],
}
SORT_BY = {
    ("dim_date", "day_name"): "day_of_week",
    ("fact_orders", "distance_band"): "distance_band_order",
    ("order_value_bands", "order_value_band"): "band_order",
}
DATE_TABLE = ("dim_date", "date_key")

# Columnas calculadas DAX solo de presentación (revisión final de la Fase 6, autorizada por el usuario).
# No sustituyen ni modifican la columna de origen: los nulos de promise_status_at_answer siguen intactos.
# promise_status_at_answer solo tiene valor en las valoraciones respondidas antes de la entrega; en el
# resto no aplica (mismo criterio que COALESCE(..., 'not_applicable') en mart_satisfaction_by_delivery).
CALCULATED_COLUMNS = {
    "fact_orders": [
        ("promise_status_label", 'COALESCE ( fact_orders[promise_status_at_answer], "Not applicable" )',
         "Etiqueta de presentación de promise_status_at_answer: 'Not applicable' donde la columna de origen es nula."),
    ],
}

# Medidas "Tooltip <medida>" (display_measures.dax): mismo formato que la medida de origen, en en-US.
TOOLTIP_PREFIX = "Tooltip "
TOOLTIP_FORMATS = {
    "#,0": 'FORMAT ( SourceValue, "#,0", "en-US" )',
    "0.00%": 'FORMAT ( SourceValue, "0.00%", "en-US" )',
    "0.0": 'FORMAT ( SourceValue, "0.0", "en-US" )',
    '"R$ "#,0.00': '"R$ " & FORMAT ( SourceValue, "#,0.00", "en-US" )',
}

# Relaciones aprobadas R1-R7: activas, varios a uno, filtro en una sola dirección.
RELATIONSHIPS = [
    ("R1_fact_orders_dim_date", "fact_orders", "purchase_date_key", "dim_date", "date_key"),
    ("R2_fact_orders_dim_customer_person", "fact_orders", "customer_unique_id", "dim_customer_person", "customer_unique_id"),
    ("R3_fact_order_items_fact_orders", "fact_order_items", "order_id", "fact_orders", "order_id"),
    ("R4_fact_payments_fact_orders", "fact_payments", "order_id", "fact_orders", "order_id"),
    ("R5_fact_reviews_fact_orders", "fact_reviews", "order_id", "fact_orders", "order_id"),
    ("R6_fact_order_items_dim_product", "fact_order_items", "product_id", "dim_product", "product_id"),
    ("R7_fact_order_items_dim_seller", "fact_order_items", "seller_id", "dim_seller", "seller_id"),
]

# Tipo de Power Query -> (tipo del modelo, cadena de formato de la columna)
TYPE_MAP = {
    "type text": ("string", None),
    "text": ("string", None),
    "type date": ("dateTime", "yyyy-mm-dd"),
    "type datetime": ("dateTime", "yyyy-mm-dd hh:nn:ss"),
    "type number": ("double", None),
    "number": ("double", None),
    "nullable number": ("double", None),
    "Int64.Type": ("int64", "0"),
    "Currency.Type": ("decimal", '"R$ "#,0.00'),
}

# Validaciones: número -> nombre de la pestaña de DAX query view
VALIDATION_TITLES = {
    "01": "Historical totals",
    "02": "Trend window",
    "03": "Monthly KPIs vs mart",
    "04": "Categories vs mart",
    "05": "Sellers vs mart",
    "06": "Punctuality by period and scope",
    "07": "Distance bands",
    "08": "Satisfaction groups",
    "09": "Payment methods",
    "10": "Installments distribution",
    "11": "Cohorts, value bands and status groups",
}


INTERACTION_FILE = POWERBI_DIR / "dax" / "interaction_checks.dax"
INTERACTION_TITLES = {
    "01": "Slicers and relationship propagation",
    "02": "Visual-level filters and ALLSELECTED",
    "03": "Full-period and historical visuals ignore slicers",
}


class BuildError(RuntimeError):
    """Error de las fuentes: el proyecto no se genera."""


# ---------------------------------------------------------------------------
# Lectura de las fuentes
# ---------------------------------------------------------------------------
def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def parse_query(path: Path) -> dict:
    """Lee un script .pq: nombre de la consulta, expresión M y columnas con su tipo."""
    text = read_text(path)
    name_match = re.search(r"^// Nombre de la consulta: (\S+)\s*$", text, re.MULTILINE)
    if not name_match:
        raise BuildError(f"{path.name}: falta la línea '// Nombre de la consulta: ...'")
    name = name_match.group(1)
    columns: list[tuple[str, str]] = []

    typed_block = re.search(r"Table\.TransformColumnTypes\(\s*\w+,\s*\{(.*?)\},\s*\"en-US\"\s*\)", text, re.DOTALL)
    table_type = re.search(r"type table \[(.*?)\]", text, re.DOTALL)
    if typed_block:
        if "\"en-US\"" not in typed_block.group(0):
            raise BuildError(f"{path.name}: la conversión de tipos debe usar la configuración regional en-US")
        for column, m_type in re.findall(r"\{\"(\w+)\",\s*(type \w+|Int64\.Type|Currency\.Type)\}", typed_block.group(1)):
            columns.append((column, m_type))
        expected = re.search(r"ExpectedColumns = \{(.*?)\}", text, re.DOTALL)
        expected_columns = re.findall(r"\"(\w+)\"", expected.group(1)) if expected else []
        if [c for c, _ in columns] != expected_columns:
            raise BuildError(f"{path.name}: las columnas tipadas no coinciden con ExpectedColumns")
        for column, m_type in re.findall(r"Table\.AddColumn\(\w+,\s*\"(\w+)\",.*,\s*(type \w+|Int64\.Type)\)\s*,?\s*$", text, re.MULTILINE):
            columns.append((column, m_type))
    elif table_type:
        for column, m_type in re.findall(r"(\w+)\s*=\s*(Int64\.Type|nullable number|number|text)", table_type.group(1)):
            columns.append((column, m_type))
    else:
        raise BuildError(f"{path.name}: no se encuentran los tipos de las columnas")

    unknown = sorted({m_type for _, m_type in columns if m_type not in TYPE_MAP})
    if unknown:
        raise BuildError(f"{path.name}: tipos sin correspondencia en el modelo: {unknown}")
    if len({c for c, _ in columns}) != len(columns):
        raise BuildError(f"{path.name}: columnas duplicadas")
    return {"name": name, "expression": text.strip() + "\n", "columns": columns, "file": path.name}


def parse_parameter(path: Path) -> str:
    text = read_text(path)
    match = re.search(r"^\".*\" meta \[.*IsParameterQuery = true.*\]\s*$", text, re.MULTILINE)
    if not match:
        raise BuildError(f"{path.name}: no se encuentra la definición del parámetro")
    meta = match.group(0).split(" meta ", 1)[1].strip()
    return f"\"{EXPORTS_FOLDER_PLACEHOLDER}\" meta {meta}"


MEASURE_HEADER = re.compile(r"^\s*//\s*(?P<folder>[^|]+?)\s*\|\s*(?P<format>.+?)\s*\|\s*(?P<description>.+?)\s*$")
MEASURE_START = re.compile(r"^\s*MEASURE\s+'_Measures'\[(?P<name>[^\]]+)\]\s*=\s*$")


def parse_measures(path: Path) -> list[dict]:
    """Lee measures.dax: cada medida va precedida por '// carpeta | formato | descripción'."""
    lines = read_text(path).splitlines()
    measures: list[dict] = []
    index = 0
    while index < len(lines):
        start = MEASURE_START.match(lines[index])
        if not start:
            index += 1
            continue
        header = MEASURE_HEADER.match(lines[index - 1]) if index > 0 else None
        if not header:
            raise BuildError(f"measures.dax, línea {index + 1}: la medida '{start.group('name')}' no tiene el comentario 'carpeta | formato | descripción'")
        body: list[str] = []
        index += 1
        while index < len(lines) and lines[index].strip():
            body.append(lines[index])
            index += 1
        if not body:
            raise BuildError(f"measures.dax: la medida '{start.group('name')}' no tiene expresión")
        indent = min(len(line) - len(line.lstrip(" ")) for line in body)
        expression = "\n".join(line[indent:].rstrip() for line in body)
        format_string = header.group("format").strip()
        measures.append({
            "name": start.group("name"),
            "folder": header.group("folder").strip(),
            "format": None if format_string == "texto" else format_string,
            "format_label": format_string,
            "description": header.group("description").strip(),
            "expression": expression,
        })
    return measures


def check_measures(kpi_measures: list[dict], display_measures: list[dict]) -> dict:
    """Comprueba las 102 medidas KPI y las de presentación: número, carpetas, duplicados de
    nombre y de expresión, y referencias a medidas."""
    if len(kpi_measures) != EXPECTED_MEASURES:
        raise BuildError(f"Se esperaban {EXPECTED_MEASURES} medidas KPI y hay {len(kpi_measures)}")
    if any(m["folder"] == DISPLAY_FOLDER for m in kpi_measures):
        raise BuildError(f"measures.dax no puede usar la carpeta {DISPLAY_FOLDER}")
    if any(m["folder"] != DISPLAY_FOLDER or m["format"] is not None for m in display_measures):
        raise BuildError(f"Las medidas de display_measures.dax deben ser de texto y estar en {DISPLAY_FOLDER}")
    measures = kpi_measures + display_measures
    names = [m["name"] for m in measures]
    duplicated_names = sorted({n for n in names if names.count(n) > 1})
    normalised = [re.sub(r"\s+", " ", m["expression"]).strip() for m in measures]
    duplicated_expressions = sorted({
        measures[i]["name"] for i, e in enumerate(normalised) if normalised.count(e) > 1
    })
    known = set(names)
    undefined: dict[str, list[str]] = {}
    for measure in measures:
        # [Nombre] sin tabla delante = referencia a medida (o a columna local de ADDCOLUMNS/ROW, que empieza por @)
        without_strings = re.sub(r'"[^"]*"', '""', measure["expression"])  # los corchetes de los textos no son referencias
        refs = re.findall(r"(?<![\w\]'])\[([^\]]+)\]", without_strings)
        missing = sorted({r for r in refs if not r.startswith("@") and r not in known})
        if missing:
            undefined[measure["name"]] = missing
    by_name = {m["name"]: m for m in measures}
    for measure in display_measures:
        if not measure["name"].startswith(TOOLTIP_PREFIX):
            continue
        source = by_name.get(measure["name"][len(TOOLTIP_PREFIX):])
        expected = TOOLTIP_FORMATS.get(source["format"]) if source else None
        expression = re.sub(r"\s+", " ", measure["expression"])
        if (source is None or expected is None or f"VAR SourceValue = [{source['name']}]" not in expression
                or expected not in expression):
            raise BuildError(f"{measure['name']}: debe formatear [{measure['name'][len(TOOLTIP_PREFIX):]}] "
                             "con el formato de la medida de origen y la configuración regional en-US")
    if duplicated_names:
        raise BuildError(f"Medidas con nombre duplicado: {duplicated_names}")
    if undefined:
        raise BuildError(f"Medidas que referencian medidas inexistentes: {undefined}")
    return {"measures": len(kpi_measures), "display_measures": len(display_measures),
            "duplicated_names": duplicated_names, "duplicated_expressions": duplicated_expressions}


def split_validations(path: Path, prefix: str = "VAL", titles: dict[str, str] | None = None) -> list[tuple[str, str, str]]:
    """Divide un archivo de consultas en (número, título, consulta) por las cabeceras '// <PREFIJO>-NN.'."""
    titles = titles or VALIDATION_TITLES
    lines = read_text(path).splitlines()
    headers = [i for i, line in enumerate(lines) if re.match(rf"^// {prefix}-\d{{2}}\. ", line)]
    numbers = [re.match(rf"^// {prefix}-(\d{{2}})\. ", lines[i]).group(1) for i in headers]
    if numbers != list(titles):
        raise BuildError(f"Las consultas de {path.name} deben ser {prefix}-{', '.join(titles)} en orden; hay {numbers}")
    sections = []
    for position, header_index in enumerate(headers):
        start = header_index - 1  # línea de guiones anterior
        end = headers[position + 1] - 1 if position + 1 < len(headers) else len(lines)
        query = "\n".join(lines[start:end]).strip() + "\n"
        if query.count("EVALUATE") != 1:
            raise BuildError(f"{prefix}-{numbers[position]} debe contener exactamente un EVALUATE")
        sections.append((numbers[position], titles[numbers[position]], query))
    return sections


# ---------------------------------------------------------------------------
# Modelo semántico (TMSL)
# ---------------------------------------------------------------------------
def build_column(table: str, column: str, m_type: str) -> dict:
    data_type, format_string = TYPE_MAP[m_type]
    definition = {"name": column, "dataType": data_type, "sourceColumn": column, "summarizeBy": "none"}
    if format_string:
        definition["formatString"] = format_string
    if column in HIDDEN_COLUMNS.get(table, []):
        definition["isHidden"] = True
    if (table, column) in SORT_BY:
        definition["sortByColumn"] = SORT_BY[(table, column)]
    if (table, column) == DATE_TABLE:
        definition["isKey"] = True
    return definition


def build_model(queries: list[dict], parameter: str, measures: list[dict]) -> dict:
    tables = []
    for query in queries:
        group, hidden = QUERY_FILES[query["file"]]
        table = {
            "name": query["name"],
            "columns": [build_column(query["name"], c, t) for c, t in query["columns"]],
            "partitions": [{
                "name": query["name"],
                "mode": "import",
                "queryGroup": group,
                "source": {"type": "m", "expression": query["expression"]},
            }],
            "annotations": [{"name": "PBI_ResultType", "value": "Table"}],
        }
        for name, expression, description in CALCULATED_COLUMNS.get(query["name"], []):
            table["columns"].append({"type": "calculated", "name": name, "dataType": "string",
                                     "expression": expression, "summarizeBy": "none", "description": description})
        if hidden:
            table["isHidden"] = True
        if query["name"] == DATE_TABLE[0]:
            table["dataCategory"] = "Time"
        for column, _ in query["columns"]:
            if (query["name"], column) in SORT_BY and SORT_BY[(query["name"], column)] not in [c for c, _ in query["columns"]]:
                raise BuildError(f"{query['name']}: la columna de ordenación de {column} no existe")
        for name in HIDDEN_COLUMNS.get(query["name"], []):
            if name not in [c for c, _ in query["columns"]]:
                raise BuildError(f"{query['name']}: la columna oculta {name} no existe")
        tables.append(table)

    tables.append({
        "name": MEASURES_TABLE,
        "columns": [{
            "type": "calculatedTableColumn", "name": "Value", "dataType": "string", "isHidden": True,
            "isNameInferred": True, "isDataTypeInferred": True, "sourceColumn": "[Value]", "summarizeBy": "none",
        }],
        "partitions": [{"name": MEASURES_TABLE, "mode": "import", "source": {"type": "calculated", "expression": "ROW ( \"Value\", BLANK () )"}}],
        "measures": [
            {k: v for k, v in {
                "name": m["name"],
                "expression": m["expression"],
                "formatString": m["format"],
                "displayFolder": m["folder"],
            }.items() if v is not None}
            for m in measures
        ],
    })

    names = {t["name"]: {c["name"] for c in t["columns"]} for t in tables}
    relationships = []
    for name, from_table, from_column, to_table, to_column in RELATIONSHIPS:
        if from_column not in names.get(from_table, set()) or to_column not in names.get(to_table, set()):
            raise BuildError(f"{name}: columna inexistente")
        relationships.append({
            "name": name, "fromTable": from_table, "fromColumn": from_column, "toTable": to_table, "toColumn": to_column,
            "fromCardinality": "many", "toCardinality": "one", "crossFilteringBehavior": "oneDirection", "isActive": True,
        })

    query_order = ["ExportsFolder"] + [q["name"] for q in queries]
    return {
        "name": PROJECT_NAME,
        "compatibilityLevel": 1600,
        "model": {
            "culture": "en-US",
            "sourceQueryCulture": "en-US",
            "defaultPowerBIDataSourceVersion": "powerBI_V3",
            "discourageImplicitMeasures": True,
            "queryGroups": [{"folder": group} for group in QUERY_GROUPS],
            "expressions": [{
                "name": "ExportsFolder",
                "kind": "m",
                "expression": parameter,
                "queryGroup": "Parameters",
                "annotations": [{"name": "PBI_ResultType", "value": "Text"}],
            }],
            "tables": tables,
            "relationships": relationships,
            "annotations": [
                # Desactiva "Fecha y hora automáticas": sin tablas de fechas ocultas
                {"name": "__PBI_TimeIntelligenceEnabled", "value": "0"},
                {"name": "PBI_QueryOrder", "value": json.dumps(query_order)},
            ],
        },
    }


# ---------------------------------------------------------------------------
# Escritura
# ---------------------------------------------------------------------------
def write_text(path: Path, text: str) -> None:
    """UTF-8 sin BOM y finales de línea CRLF, como Power BI Desktop."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="\r\n") as handle:
        handle.write(text)


def write_json(path: Path, data: dict) -> None:
    write_text(path, json.dumps(data, indent=2, ensure_ascii=False) + "\n")


def reset_dir(path: Path) -> None:
    """Borra una carpeta generada. Solo se permite dentro de los dos proyectos PBIP."""
    resolved = path.resolve()
    if not any(resolved.is_relative_to(root.resolve()) for root in (SEMANTIC_DIR, REPORT_DIR)):
        raise BuildError(f"Ruta fuera del proyecto: {resolved}")
    if resolved.exists():
        shutil.rmtree(resolved)


def convert_to_tmdl(model: dict) -> dict:
    """TMSL -> TMDL con el serializador de Power BI Desktop (también valida el modelo)."""
    definition_dir = SEMANTIC_DIR / "definition"
    with tempfile.TemporaryDirectory() as temp:
        bim = Path(temp) / "model.bim"
        bim.write_text(json.dumps(model, ensure_ascii=False), encoding="utf-8")
        summary_file = Path(temp) / "summary.json"
        command = [
            "powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(CONVERTER),
            "-BimPath", str(bim), "-OutputFolder", str(definition_dir), "-SummaryPath", str(summary_file),
        ]
        result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace")
        if result.returncode != 0:
            raise BuildError("La conversión a TMDL ha fallado:\n" + result.stdout + result.stderr)
        return json.loads(summary_file.read_text(encoding="utf-8-sig"))


def write_semantic_model(model: dict, validations: list[tuple[str, str, str]],
                         interaction_checks: list[tuple[str, str, str]]) -> dict:
    SEMANTIC_DIR.mkdir(parents=True, exist_ok=True)
    write_json(SEMANTIC_DIR / "definition.pbism", {
        "$schema": f"{SCHEMA_BASE}/item/semanticModel/definitionProperties/1.0.0/schema.json",
        "version": "4.2",
        "settings": {},
    })
    summary = convert_to_tmdl(model)
    queries_dir = SEMANTIC_DIR / "DAXQueries"
    reset_dir(queries_dir)
    for number, title, query in validations:
        write_text(queries_dir / f"VAL-{number} {title}.dax", query)
    for number, title, query in interaction_checks:
        write_text(queries_dir / f"INT-{number} {title}.dax", query)
    return summary


def check_report_fields(model: dict) -> int:
    """Cada medida y columna usada por un visual debe existir en el modelo."""
    known = {("Measure", t["name"], ms["name"]) for t in model["model"]["tables"] for ms in t.get("measures", [])}
    known |= {("Column", t["name"], col["name"]) for t in model["model"]["tables"] for col in t["columns"]}
    references = 0
    for visual_file in (REPORT_DIR / "definition" / "pages").rglob("visual.json"):
        refs = report_pages.collect_field_refs(json.loads(read_text(visual_file)))
        missing = sorted({f"{kind} {table}[{prop}]" for kind, table, prop in refs if (kind, table, prop) not in known})
        if missing:
            raise BuildError(f"{visual_file.parent.name}: campos inexistentes en el modelo: {missing}")
        references += len(refs)
    return references


def write_report() -> list[dict]:
    """Informe PBIR: tema registrado y las seis páginas definidas en report_pages.py."""
    report = f"{SCHEMA_BASE}/item/report"
    write_json(REPORT_DIR / "definition.pbir", {
        "$schema": f"{report}/definitionProperties/2.0.0/schema.json",
        "version": "4.0",
        "datasetReference": {"byPath": {"path": f"../{PROJECT_NAME}.SemanticModel"}},
    })
    definition = REPORT_DIR / "definition"
    reset_dir(definition)
    theme_name = THEME_FILE.name
    resources = REPORT_DIR / "StaticResources" / "RegisteredResources"
    reset_dir(resources)
    resources.mkdir(parents=True, exist_ok=True)
    json.loads(read_text(THEME_FILE))  # el tema debe ser JSON válido
    write_text(resources / theme_name, read_text(THEME_FILE))
    write_json(definition / "version.json", {"$schema": f"{report}/definition/versionMetadata/1.0.0/schema.json", "version": "2.0.0"})
    write_json(definition / "report.json", {
        # report/3.3.0 incluye settings.locale: configuración regional propia del informe, con
        # prioridad sobre la del sistema y el navegador. No cambia la cultura del modelo (en-US)
        # ni las cadenas de formato de las medidas; solo cómo se muestran números y fechas.
        "$schema": f"{report}/definition/report/3.3.0/schema.json",
        "themeCollection": {
            "customTheme": {
                "name": theme_name,
                "reportVersionAtImport": {"visual": "2.4.0", "report": "3.0.0", "page": "2.0.0"},
                "type": "RegisteredResources",
            }
        },
        "resourcePackages": [{
            "name": "RegisteredResources", "type": "RegisteredResources",
            "items": [{"name": theme_name, "path": theme_name, "type": "CustomTheme"}],
        }],
        "settings": {"useStylableVisualContainerHeader": True, "defaultDrillFilterOtherVisuals": True, "locale": "en-US"},
    })
    pages = report_pages.write_pages(definition, write_json)
    write_json(POWERBI_DIR / f"{PROJECT_NAME}.pbip", {
        "$schema": f"{SCHEMA_BASE}/pbip/pbipProperties/1.0.0/schema.json",
        "version": "1.0",
        "artifacts": [{"report": {"path": f"{PROJECT_NAME}.Report"}}],
        "settings": {"enableAutoRecovery": True},
    })
    return pages


def write_catalog(measures: list[dict], checks: dict) -> None:
    """Inventario de medidas generado: carpeta, formato, descripción y definición DAX."""
    folders: dict[str, list[dict]] = {}
    for measure in measures:
        folders.setdefault(measure["folder"], []).append(measure)
    lines = [
        "# Catálogo de medidas DAX",
        "",
        "> Archivo generado por `powerbi/tools/build_pbip.py` a partir de `dax/measures.dax`. No editar a mano.",
        "",
        f"Todas las medidas están en la tabla `{MEASURES_TABLE}` del modelo: **{checks['measures']} medidas KPI** "
        f"(`dax/measures.dax`, validadas en la entrega 1) y **{checks['display_measures']} medidas de presentación** "
        f"(`dax/display_measures.dax`, carpeta `{DISPLAY_FOLDER}`), que solo componen textos de subtítulos a partir "
        "de medidas KPI y no calculan ningún indicador.",
        "",
        "- **Nombres duplicados:** ninguno (el generador se detiene si los hay).",
        "- **Expresiones idénticas:** " + (", ".join(f"`{n}`" for n in checks["duplicated_expressions"]) if checks["duplicated_expressions"] else "ninguna") + ".",
        "- **Referencias a medidas inexistentes:** ninguna (el generador se detiene si las hay).",
        "",
        "## Formatos",
        "",
        "| Formato | Uso |",
        "|---|---|",
        "| `\"R$ \"#,0.00` | Importes en reales, con 2 decimales |",
        "| `#,0` | Recuentos |",
        "| `0.00%` | Tasas y cuotas: la medida devuelve una fracción (0,0678 → 6,78 %) |",
        "| `0.00` / `0.0` | Medias y medianas |",
        "| `0` | Rankings e indicadores 0/1 |",
        "| texto | Medida de texto, sin cadena de formato |",
        "",
        "Power BI muestra los separadores decimales y de miles según la configuración regional de quien ve el informe.",
        "",
        "## Resumen por carpeta",
        "",
        "| Carpeta | Medidas |",
        "|---|---:|",
    ]
    lines += [f"| {folder} | {len(items)} |" for folder, items in folders.items()]
    for folder, items in folders.items():
        lines += ["", f"## {folder}", "", "| # | Medida | Formato | Definición (población, numerador / denominador) |", "|---:|---|---|---|"]
        for position, measure in enumerate(items, 1):
            description = measure["description"].replace("|", "\\|")
            lines.append(f"| {position} | `{measure['name']}` | `{measure['format_label']}` | {description} |")
        lines += ["", "<details><summary>Expresiones DAX</summary>", ""]
        for measure in items:
            lines += [f"**{measure['name']}**", "", "```dax", measure["expression"], "```", ""]
        lines += ["</details>"]
    write_text(CATALOG_FILE, "\n".join(lines) + "\n")


def main() -> int:
    try:
        parameter = parse_parameter(POWER_QUERY_DIR / PARAMETER_FILE)
        queries = [parse_query(POWER_QUERY_DIR / file) for file in QUERY_FILES]
        kpi_measures = parse_measures(MEASURES_FILE)
        display_measures = parse_measures(DISPLAY_MEASURES_FILE)
        checks = check_measures(kpi_measures, display_measures)
        measures = kpi_measures + display_measures
        validations = split_validations(VALIDATION_FILE)
        interaction_checks = split_validations(INTERACTION_FILE, "INT", INTERACTION_TITLES)
        model = build_model(queries, parameter, measures)
        summary = write_semantic_model(model, validations, interaction_checks)
        pages = write_report()
        field_refs = check_report_fields(model)
        write_catalog(measures, checks)
    except BuildError as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 1
    print(f"Proyecto generado en {POWERBI_DIR}")
    print(f"  Tablas: {summary['tables']} | columnas: {summary['columns']} | medidas: {summary['measures']} | relaciones: {summary['relationships']}")
    print(f"  Consultas M: {summary['m_partitions']} | parámetros: {summary['expressions']} | validaciones DAX: {len(validations)}")
    print(f"  Medidas KPI: {checks['measures']} | medidas de presentación: {checks['display_measures']}")
    print(f"  Validación del modelo (TOM): {summary['validation_errors']} errores | TMDL releído: {summary['roundtrip']}")
    print(f"  Páginas: {len(pages)} | visuales: {sum(p['visuals'] for p in pages)} | referencias a campos verificadas: {field_refs}")
    if checks["duplicated_expressions"]:
        print(f"  Aviso: expresiones idénticas en {checks['duplicated_expressions']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
