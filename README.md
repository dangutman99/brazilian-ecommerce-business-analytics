# Brazilian E-Commerce Business Performance & Customer Analytics

🇪🇸 [Español](#español) · 🇬🇧 [English](#english)

---

## Español

### Descripción

Proyecto final de Data Analytics que analiza el rendimiento de negocio y el comportamiento de los clientes de **Olist**, un marketplace brasileño de comercio electrónico. El proyecto cubre el ciclo completo de análisis: carga de datos, auditoría de calidad, Data Cleaning, Exploratory Data Analysis (EDA), Feature Engineering, consultas SQL y un dashboard interactivo en Power BI.

### Dataset

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle). Contiene unos 100.000 pedidos realizados entre 2016 y 2018, distribuidos en 9 tablas relacionadas:

| Archivo | Contenido |
|---|---|
| `olist_orders_dataset.csv` | Pedidos, estado y fechas del ciclo de vida |
| `olist_order_items_dataset.csv` | Artículos de cada pedido, precio y coste de envío |
| `olist_order_payments_dataset.csv` | Métodos de pago, cuotas e importes |
| `olist_order_reviews_dataset.csv` | Valoraciones y comentarios de los clientes |
| `olist_customers_dataset.csv` | Clientes y su ubicación |
| `olist_sellers_dataset.csv` | Vendedores y su ubicación |
| `olist_products_dataset.csv` | Catálogo de productos y atributos físicos |
| `olist_geolocation_dataset.csv` | Coordenadas por prefijo de código postal |
| `product_category_name_translation.csv` | Traducción de categorías (portugués → inglés) |

> Los datos originales no se incluyen en el repositorio. Descárgalos desde Kaggle y colócalos en `data/raw/`.

### Estructura del proyecto

```
brazilian-ecommerce-project/
├── data/
│   ├── raw/                  # CSV originales (no versionados, nunca se modifican)
│   ├── processed/            # Datasets limpios *_clean.csv (no versionados)
│   └── analytics/            # Base de datos SQLite y exportaciones para Power BI (generadas, no versionadas)
├── notebooks/
│   ├── 01_data_loading.ipynb     # Fase 1: carga y exploración inicial
│   ├── 02_data_quality.ipynb     # Fase 2: auditoría de calidad
│   ├── 03_data_cleaning.ipynb    # Fase 3: limpieza y preparación
│   ├── 04_exploratory_data_analysis.ipynb  # Fase 4: EDA
│   └── 05_sql_analysis.ipynb     # Fase 5: análisis SQL y modelo analítico
├── src/
│   ├── data_loading.py       # Carga de datos originales y procesados (con tipos)
│   ├── data_quality.py       # Funciones de auditoría y validación
│   ├── data_cleaning.py      # Funciones de limpieza, Feature Engineering y KPIs
│   ├── eda.py                # Tablas analíticas y resúmenes para el EDA
│   ├── sql_database.py       # Construcción, consulta y exportación de la base de datos SQLite
│   └── insights_check.py     # Verificación de las cifras del informe de conclusiones (Fase 7)
├── sql/                      # Capa SQL: setup, staging, core, marts, análisis y validación
├── powerbi/                  # Dashboard de Power BI (Fase 6): proyecto PBIP, fuentes DAX/M y scripts
├── reports/
│   ├── data_cleaning_report.md   # Informe de limpieza (Fase 3)
│   ├── eda_report.md             # Informe del EDA (Fase 4)
│   ├── sql_analysis_report.md    # Informe del análisis SQL (Fase 5)
│   ├── powerbi_dashboard_report.md         # Informe del dashboard (Fase 6)
│   ├── powerbi_validation_report.md        # Validación del modelo de Power BI (Fase 6)
│   ├── powerbi_interaction_test_report.md  # Pruebas de interacción (Fase 6)
│   ├── business_insights_report.md         # Conclusiones y recomendaciones de negocio (Fase 7)
│   └── figures/powerbi/          # Capturas del dashboard
├── requirements.txt
└── README.md
```

### Herramientas

Python · Pandas · NumPy · SQL · Power BI · Jupyter Notebook · Visual Studio Code · GitHub

### Instalación y reproducción

```bash
# 1. Crear el entorno virtual
python -m venv .venv

# 2. Activarlo (Windows)
.venv\Scripts\activate
#    Activarlo (macOS / Linux)
source .venv/bin/activate

# 3. Instalar dependencias
python -m pip install -r requirements.txt
```

Después, coloca los 9 CSV de Kaggle en `data/raw/` y ejecuta los notebooks en orden (01 → 05). El notebook 03 genera los datasets limpios en `data/processed/`, y el notebook 05 construye la base de datos SQLite y las exportaciones en `data/analytics/`. Con las exportaciones generadas, el dashboard se abre con `powerbi/open_dashboard.cmd` (ver [Dashboard de Power BI](#dashboard-de-power-bi)). Para cargar los datasets limpios con sus tipos de datos correctos:

```python
from pathlib import Path
from src.data_loading import load_processed_datasets

datasets = load_processed_datasets(Path("data/processed"))
```

### Datos procesados

Los 9 datasets limpios conservan los identificadores originales y la estructura relacional. Principales cambios:

- Fechas convertidas a `datetime` y códigos postales como texto de 5 dígitos.
- `geolocation` agregada a una fila por código postal: de 1.000.163 a 19.015 filas.
- Indicadores de calidad que excluyen registros solo de las métricas afectadas, sin eliminarlos.
- Variables logísticas en `orders`: tiempos de entrega, retraso (`is_late_delivery`, solo para pedidos entregados), resultado de la entrega (`delivery_outcome`) y validez logística.

El detalle completo está en [reports/data_cleaning_report.md](reports/data_cleaning_report.md).

### Definiciones de métricas comerciales

Se calculan sobre pedidos con estado `delivered`:

| Métrica | Definición |
|---|---|
| Product Revenue | `SUM(price)` |
| Freight Revenue | `SUM(freight_value)` |
| Gross Sales Value | `SUM(price + freight_value)` |
| Product AOV | Product Revenue / pedidos entregados |
| Total AOV | Gross Sales Value / pedidos entregados |

### Análisis SQL y modelo analítico

Base de datos SQLite (incluida en Python, sin dependencias adicionales) construida desde los datasets procesados con una arquitectura de tres capas:

- **Staging:** copia 1:1 de los 9 CSV procesados, con tipos estrictos y claves primarias.
- **Core:** modelo dimensional en estrella con claves primarias y foráneas: dimensiones de fecha, persona, vendedor y producto, y hechos de pedidos, artículos, pagos y valoraciones.
- **Marts:** vistas analíticas para Power BI (KPIs mensuales, poblaciones logísticas, cohortes, categorías, vendedores, rutas y satisfacción).

Incluye 52 consultas SQL de análisis organizadas en seis bloques de negocio. La construcción es reproducible desde cero y se valida frente a Python y la Fase 4. Se exportan 15 fuentes CSV para Power BI.

Para reconstruir la base de datos y las exportaciones:

```python
from pathlib import Path
from src.sql_database import EXPORTS_SUBDIR, build_database, export_tables

conn, build_log = build_database(Path("."), fresh=True)
export_tables(conn, Path(".") / EXPORTS_SUBDIR)
```

El detalle completo está en [reports/sql_analysis_report.md](reports/sql_analysis_report.md) y en [sql/README.md](sql/README.md).

### Dashboard de Power BI

Dashboard interactivo de seis páginas, construido como proyecto de Power BI Desktop en formato **PBIP**: modelo semántico en TMDL e informe en PBIR. Todo el proyecto se genera por código a partir de las fuentes de `powerbi/` (consultas Power Query, medidas DAX, definición de páginas y tema), sin pasos manuales.

**Datos.** El modelo carga las 15 exportaciones CSV de la Fase 5 (`data/analytics/exports/`) sin recalcular nada en Power Query. Antes de abrir el proyecto, el script de apertura comprueba con SHA-256 que son idénticas a las validadas en la Fase 5.

**Modelo semántico.**
- **17 tablas:** 4 dimensiones, 4 hechos, 7 marts y 2 tablas auxiliares.
- **7 relaciones:** varios a uno y de filtro único.
- **137 medidas:** 106 KPI y 31 medidas de texto de presentación (subtítulos, notas y tooltips).
- **Definiciones aprobadas en fases anteriores:** ingresos solo de pedidos entregados; puntualidad sobre la población G′ y duraciones sobre E; última valoración por pedido; métricas de vendedor y ruta solo con pedidos de un único vendedor.

**Páginas.** El periodo por defecto es la ventana de tendencias (enero de 2017 – agosto de 2018). Los segmentadores de periodo, mes y estado del cliente están sincronizados entre páginas.

| Página | Contenido |
|---|---|
| Executive Overview | KPI principales (ventas, pedidos entregados, ticket medio, clientes, puntualidad y valoración), evolución mensual de ventas y crecimiento enero-agosto 2018 frente a 2017 |
| Sales & Orders | Pedidos e ingresos mensuales, estados de pedido, distribución del valor por pedido, artículos por pedido y ticket medio |
| Customer Analytics | Clientes nuevos y recurrentes, tasa de recurrencia, curva y matriz de retención por cohortes y clientes por estado |
| Product & Seller Performance | Pareto de categorías, concentración de ingresos por vendedor, puntualidad frente a satisfacción y vendedores con mayor tasa de retraso |
| Geography & Logistics | Tasa de retraso con intervalo de confianza, retraso por estado, ámbito y distancia, rutas principales y sensibilidad a la población |
| Payments & Customer Satisfaction | Métodos de pago y cuotas, distribución de valoraciones y satisfacción según el resultado de la entrega |

**Validación.** El modelo y el dashboard se validaron en una sesión nueva de Power BI Desktop:
- 17/17 tablas cargadas, 7/7 relaciones y 137/137 medidas sin errores;
- 11 validaciones de KPI (VAL-01 a VAL-11) frente a las fases 4 y 5;
- 3 comprobaciones de interacción (INT-01 a INT-03);
- 11 pruebas de interactividad realizadas en la interfaz (filtros, filtrado cruzado, tooltips y expansión de matrices), todas superadas.

**Entregables:**

| Entregable | Ubicación |
|---|---|
| Proyecto de Power BI (PBIP) | [powerbi/olist_dashboard.pbip](powerbi/olist_dashboard.pbip), con [olist_dashboard.SemanticModel/](powerbi/olist_dashboard.SemanticModel) y [olist_dashboard.Report/](powerbi/olist_dashboard.Report) |
| Modelo semántico (17 tablas, 7 relaciones, 137 medidas) | [powerbi/model/semantic_model.md](powerbi/model/semantic_model.md) |
| Dashboard de seis páginas | [powerbi/docs/dashboard_specification.md](powerbi/docs/dashboard_specification.md) y capturas en [reports/figures/powerbi/](reports/figures/powerbi) |
| Scripts de generación y automatización | [powerbi/tools/](powerbi/tools) (`build_pbip.py` genera el proyecto; `open_dashboard.ps1` lo abre, actualiza y valida) y [powerbi/open_dashboard.cmd](powerbi/open_dashboard.cmd) |
| Catálogo de medidas | [powerbi/dax/measure_catalog.md](powerbi/dax/measure_catalog.md) |
| Informe de validación | [reports/powerbi_validation_report.md](reports/powerbi_validation_report.md) |
| Informe del dashboard y pruebas de interacción | [reports/powerbi_dashboard_report.md](reports/powerbi_dashboard_report.md) y [reports/powerbi_interaction_test_report.md](reports/powerbi_interaction_test_report.md) |

**Uso.** Requiere Windows y Power BI Desktop. Con las exportaciones de la Fase 5 en `data/analytics/exports/`, se ejecuta `powerbi/open_dashboard.cmd`: abre el proyecto, carga los datos y ejecuta las validaciones. El detalle completo está en [powerbi/README.md](powerbi/README.md).

### Conclusiones y recomendaciones

Resultado de la Fase 7. Detalle completo, con cifras, poblaciones y niveles de evidencia, en [reports/business_insights_report.md](reports/business_insights_report.md). Las 392 cifras del informe se verifican desde las exportaciones con `python src/insights_check.py`.

**Conclusiones principales:**
- **Crecimiento sin recompra:** el crecimiento procede de captar clientes nuevos. Entre periodos consolidados, los pedidos crecen un +22,0 %. En 2018 la actividad cae (−8,18 % de pedidos de mayo-agosto frente a enero-abril), en todos los estados con volumen suficiente salvo SP y concentrada en cuatro categorías; su causa no se puede determinar con estos datos.
- **Concentración:** 297 vendedores (el 10 %) generan el 67,11 % del Product Revenue, y 18 categorías el 80 %.
- **Retención:** solo el 2,11 % de los clientes vuelve a comprar otro día; la retención al mes siguiente es del 0,48 %.
- **Logística:** holgada de media (10 días reales frente a 24 prometidos), pero los retrasos llegan al 15,15 % en temporada alta y se concentran en la cola de ciertas rutas, como SP → RJ (14,26 %).
- **Satisfacción:** los pedidos tardíos o no completados reciben el 9,35 % de las valoraciones y el 47,9 % de las de 1 estrella. Es una asociación retrospectiva, no un efecto causal.

**Acciones prioritarias:**
1. Avisos proactivos antes de que venza el plazo de entrega.
2. Diagnóstico por vendedor de la caída de 2018.
3. Plan de capacidad logística para la temporada alta.

### Fases del proyecto

| Fase | Contenido | Estado |
|---|---|---|
| 1 | Configuración del proyecto y carga de datos | ✅ Completada |
| 2 | Data Quality Assessment | ✅ Completada |
| 3 | Data Cleaning & Data Preparation | ✅ Completada |
| 4 | Exploratory Data Analysis (EDA) | ✅ Completada |
| 5 | Análisis SQL | ✅ Completada |
| 6 | Dashboard en Power BI | ✅ Completada |
| 7 | Conclusiones y recomendaciones de negocio | ✅ Completada |

---

## English

### Overview

Data Analytics capstone project analysing the business performance and customer behaviour of **Olist**, a Brazilian e-commerce marketplace. It covers the full analytics workflow: data loading, data quality assessment, Data Cleaning, Exploratory Data Analysis (EDA), Feature Engineering, SQL queries and an interactive Power BI dashboard.

### Dataset

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle). Around 100,000 orders placed between 2016 and 2018, split across 9 related tables: orders, order items, payments, reviews, customers, sellers, products, geolocation and a product category translation table (Portuguese → English).

> Raw data is not included in this repository. Download it from Kaggle and place the CSV files in `data/raw/`.

### Project structure

- `data/raw/` – original CSV files (not versioned, never modified)
- `data/processed/` – cleaned `*_clean.csv` datasets (not versioned)
- `data/analytics/` – SQLite database and Power BI exports (generated, not versioned)
- `notebooks/` – one Jupyter Notebook per phase (01 loading, 02 data quality, 03 data cleaning, 04 EDA, 05 SQL analysis)
- `src/` – reusable modules: `data_loading`, `data_quality`, `data_cleaning`, `eda`, `sql_database`, and `insights_check`, which verifies the figures in the business insights report (Phase 7)
- `sql/` – SQL layer: setup, staging, core, marts, analysis and validation scripts
- `powerbi/` – Power BI dashboard (Phase 6): PBIP project, DAX/M sources and scripts
- `reports/` – reports, including the [data cleaning report](reports/data_cleaning_report.md), the [EDA report](reports/eda_report.md), the [SQL analysis report](reports/sql_analysis_report.md), the [dashboard report](reports/powerbi_dashboard_report.md), the [Power BI validation report](reports/powerbi_validation_report.md), the [interaction test report](reports/powerbi_interaction_test_report.md) and the [business insights report](reports/business_insights_report.md) (in Spanish), plus dashboard screenshots in `reports/figures/powerbi/`

### Tech stack

Python · Pandas · NumPy · SQL · Power BI · Jupyter Notebook · Visual Studio Code · GitHub

### Setup and reproduction

```bash
python -m venv .venv
.venv\Scripts\activate          # Windows
source .venv/bin/activate       # macOS / Linux
python -m pip install -r requirements.txt
```

Place the 9 Kaggle CSV files in `data/raw/` and run the notebooks in order (01 → 05). Notebook 03 writes the cleaned datasets to `data/processed/`, and notebook 05 builds the SQLite database and the exports in `data/analytics/`. Once the exports exist, open the dashboard with `powerbi/open_dashboard.cmd` (see [Power BI dashboard](#power-bi-dashboard)). Load the cleaned datasets with their proper data types using `src.data_loading.load_processed_datasets`.

### Processed data

The 9 cleaned datasets keep the original identifiers and relational structure:

- Dates are parsed as datetimes and zip codes are stored as 5-digit text.
- `geolocation` is aggregated to one row per zip code (from 1,000,163 to 19,015 rows).
- Quality flags exclude records only from the metrics they affect, without deleting them.
- `orders` gains logistics features: delivery times, delay (`is_late_delivery`, delivered orders only), delivery outcome (`delivery_outcome`) and logistic validity.

### Commercial metrics

Computed on `delivered` orders:

| Metric | Definition |
|---|---|
| Product Revenue | `SUM(price)` |
| Freight Revenue | `SUM(freight_value)` |
| Gross Sales Value | `SUM(price + freight_value)` |
| Product AOV | Product Revenue / delivered orders |
| Total AOV | Gross Sales Value / delivered orders |

### SQL analysis and analytical data model

A SQLite database (bundled with Python, no extra dependencies) built from the processed datasets with a three-layer architecture:

- **Staging:** 1:1 copy of the 9 processed CSV files, with strict types and primary keys.
- **Core:** dimensional star schema with primary and foreign keys: date, person, seller and product dimensions, and order, order item, payment and review facts.
- **Marts:** analytical views for Power BI (monthly KPIs, logistics populations, cohorts, categories, sellers, routes and satisfaction).

It includes 52 SQL analysis queries grouped into six business blocks. The build is reproducible from scratch and validated against Python and Phase 4. 15 CSV sources are exported for Power BI. Rebuild the database and the exports with `src.sql_database.build_database` and `export_tables`; see the [SQL analysis report](reports/sql_analysis_report.md) and [sql/README.md](sql/README.md) for details (in Spanish).

### Power BI dashboard

A six-page interactive dashboard built as a Power BI Desktop project in **PBIP** format: TMDL semantic model and PBIR report. The whole project is generated from the sources in `powerbi/` (Power Query scripts, DAX measures, page definitions and theme), with no manual steps.

**Data.** The model loads the 15 CSV exports from Phase 5 (`data/analytics/exports/`) and recomputes nothing in Power Query. Before opening the project, the launcher checks with SHA-256 that they are identical to the exports validated in Phase 5.

**Semantic model.**
- **17 tables:** 4 dimensions, 4 facts, 7 marts and 2 auxiliary tables.
- **7 relationships:** many-to-one, single-direction filtering.
- **137 measures:** 106 KPIs and 31 text measures for presentation (subtitles, notes and tooltips).
- **Definitions approved in earlier phases:** revenue from delivered orders only; punctuality on population G′ and durations on population E; latest review per order; seller and route metrics on single-seller orders only.

**Pages.** The default period is the trend window (January 2017 – August 2018). The period, month and customer state slicers are synced across pages.

| Page | Content |
|---|---|
| Executive Overview | Headline KPIs (sales, delivered orders, average order value, customers, on-time delivery and review score), monthly sales trend and January–August 2018 vs 2017 growth |
| Sales & Orders | Monthly orders and revenue, order statuses, order value distribution, items per order and average order value |
| Customer Analytics | New vs returning customers, repeat rate, cohort retention curve and matrix, and customers by state |
| Product & Seller Performance | Category Pareto, seller revenue concentration, seller punctuality vs satisfaction and sellers with the highest delay rate |
| Geography & Logistics | Delay rate with confidence interval, delay by state, shipping scope and distance, top routes and population sensitivity |
| Payments & Customer Satisfaction | Payment methods and installments, review score distribution and satisfaction by delivery outcome |

**Validation.** The model and the dashboard were validated in a fresh Power BI Desktop session:
- 17/17 tables loaded, 7/7 relationships and 137/137 measures without errors;
- 11 KPI validations (VAL-01 to VAL-11) against Phases 4 and 5;
- 3 interaction checks (INT-01 to INT-03);
- 11 interactivity tests run in the user interface (filters, cross-filtering, tooltips and matrix expansion), all passed.

**Deliverables:**

| Deliverable | Location |
|---|---|
| Power BI project (PBIP) | [powerbi/olist_dashboard.pbip](powerbi/olist_dashboard.pbip), with [olist_dashboard.SemanticModel/](powerbi/olist_dashboard.SemanticModel) and [olist_dashboard.Report/](powerbi/olist_dashboard.Report) |
| Semantic model (17 tables, 7 relationships, 137 measures) | [powerbi/model/semantic_model.md](powerbi/model/semantic_model.md) |
| Six-page dashboard | [powerbi/docs/dashboard_specification.md](powerbi/docs/dashboard_specification.md) and screenshots in [reports/figures/powerbi/](reports/figures/powerbi) |
| Generation and automation scripts | [powerbi/tools/](powerbi/tools) (`build_pbip.py` generates the project; `open_dashboard.ps1` opens, refreshes and validates it) and [powerbi/open_dashboard.cmd](powerbi/open_dashboard.cmd) |
| Measure catalog | [powerbi/dax/measure_catalog.md](powerbi/dax/measure_catalog.md) |
| Validation report | [reports/powerbi_validation_report.md](reports/powerbi_validation_report.md) |
| Dashboard report and interaction tests | [reports/powerbi_dashboard_report.md](reports/powerbi_dashboard_report.md) and [reports/powerbi_interaction_test_report.md](reports/powerbi_interaction_test_report.md) |

**Usage.** Requires Windows and Power BI Desktop. With the Phase 5 exports in `data/analytics/exports/`, run `powerbi/open_dashboard.cmd`: it opens the project, loads the data and runs the validations. See [powerbi/README.md](powerbi/README.md) for details (in Spanish).

### Business insights

Phase 7 outcome. Full report, with figures, populations and evidence levels, in [reports/business_insights_report.md](reports/business_insights_report.md) (in Spanish). All 392 figures in the report are verified against the exports with `python src/insights_check.py`.

**Key findings:**
- **Growth without repeat purchases:** growth comes from acquiring new customers. Between consolidated periods, orders grew by +22.0%. In 2018 activity declined (−8.18% orders in May–August vs January–April), in every state with sufficient volume except SP and concentrated in four categories; the data do not allow its cause to be determined.
- **Concentration:** 297 sellers (10%) generate 67.11% of product revenue, and 18 categories account for 80%.
- **Retention:** only 2.11% of customers buy again on a different day; next-month retention is 0.48%.
- **Logistics:** deliveries are generally ahead of schedule (10 actual vs 24 promised days), but late deliveries reach 15.15% in peak season and concentrate in the tail of certain routes such as SP → RJ (14.26%).
- **Satisfaction:** late or unfulfilled orders receive 9.35% of reviews but 47.9% of 1-star reviews. This is a retrospective association, not a causal effect.

**Priority actions:**
1. Proactive notices before the promised delivery date expires.
2. A seller-level diagnosis of the 2018 decline.
3. A logistics capacity plan for peak season.

### Roadmap

| Phase | Scope | Status |
|---|---|---|
| 1 | Project setup and data loading | ✅ Done |
| 2 | Data Quality Assessment | ✅ Done |
| 3 | Data Cleaning & Data Preparation | ✅ Done |
| 4 | Exploratory Data Analysis (EDA) | ✅ Done |
| 5 | SQL analysis | ✅ Done |
| 6 | Power BI dashboard | ✅ Done |
| 7 | Business insights and recommendations | ✅ Done |
