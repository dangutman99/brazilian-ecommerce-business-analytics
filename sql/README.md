# SQL: capa analítica (Fase 5)

Esta carpeta contiene toda la lógica SQL del proyecto. Los archivos `.sql` son la fuente de verdad. `src/sql_database.py` solo los ejecuta en orden, carga la capa de staging y exporta las fuentes de Power BI.

- **Motor:** SQLite, versión 3.44.0 o superior. Viene incluido en Python, así que no hace falta instalar nada.
- **Base de datos generada:** `data/analytics/olist_analytics.db`. No se versiona.
- **Exportaciones para Power BI:** `data/analytics/exports/*.csv`. Tampoco se versionan.

## Cómo reconstruir la base de datos

Desde la raíz del proyecto, con el entorno virtual activado y los CSV procesados en `data/processed/`:

```python
from pathlib import Path
from src.sql_database import build_database, export_tables, EXPORTS_SUBDIR

conn, build_log = build_database(Path("."), fresh=True)   # staging → core → vistas → marts
export_tables(conn, Path(".") / EXPORTS_SUBDIR)            # fuentes de Power BI
```

El notebook `notebooks/05_sql_analysis.ipynb` hace lo mismo y, además, ejecuta todas las validaciones.

Todos los scripts son idempotentes:
- `00_setup/01_drop_objects.sql` elimina los objetos en orden inverso de dependencias.
- Cada script hace `DROP … IF EXISTS` antes de `CREATE`.

Por eso la construcción se puede repetir sobre una base de datos existente (`fresh=False`) sin duplicar datos.

## Estructura y orden de ejecución

```
sql/
├── 00_setup/
│   ├── 00_checks.sql                  # Versión de SQLite, funciones matemáticas, claves foráneas
│   └── 01_drop_objects.sql            # Elimina todos los objetos (reconstrucción idempotente)
├── 01_staging/
│   └── 01_create_staging.sql          # 9 tablas stg_* STRICT (la carga la hace Python)
├── 02_core/
│   ├── 01_dim_date.sql                # Día natural; CTE recursiva
│   ├── 02_dim_customer.sql            # Registro de cliente de cada pedido (interno, no se exporta)
│   ├── 03_dim_customer_person.sql     # Persona: recurrencia y cohorte (lógica única)
│   ├── 04_dim_seller.sql
│   ├── 05_dim_product.sql             # Producto con su categoría (category_label)
│   ├── 06_dim_geolocation.sql         # Referencia de coordenadas (no se exporta)
│   ├── 07_fact_orders.sql             # Pedido: ubicación del cliente, reglas de G′ y poblaciones
│   ├── 08_fact_order_items.sql        # Artículo: única fuente de ingresos (D2)
│   ├── 09_fact_payments.sql
│   ├── 10_fact_reviews.sql
│   └── 11_indexes.sql
├── 03_marts/
│   ├── 01_vw_items_by_order.sql       # Artículos agregados por pedido
│   ├── 02_vw_payments_by_order.sql    # Pagos agregados por pedido
│   ├── 03_vw_order_summary.sql        # Tabla analítica por pedido
│   ├── 04_vw_customer_summary.sql     # Persona con pedidos entregados
│   ├── 05_mart_* … 11_mart_*.sql      # 7 marts para Power BI
│   └── 12_vw_fact_orders_export.sql   # Fuente de fact_orders.csv (Fase 6, D1)
├── 04_analysis/                       # Consultas de negocio (no crean objetos)
│   ├── 01_business_performance.sql
│   ├── 02_customer_analytics.sql
│   ├── 03_product_category.sql
│   ├── 04_seller_geographic.sql
│   ├── 05_payments_logistics.sql
│   └── 06_customer_satisfaction.sql
└── 05_validation/                     # Consultas de validación (no crean objetos)
    ├── 01_grain_and_keys.sql          # V02, V04, V17
    ├── 02_referential_integrity.sql   # V03, V18 (ubicación)
    └── 03_population_flags.sql        # Poblaciones; pertenencia para V12 y V15
```

- **Orden de construcción:** `00_setup` → `01_staging` (más la carga desde Python) → `02_core` → `03_marts`, en el orden numérico de cada carpeta.
- **Archivos de consultas:** `04_analysis` y `05_validation` contienen consultas con nombre. Cada una empieza con un marcador `-- name: <nombre>`, y `src.sql_database.load_named_queries` las separa.

## Modelo de datos

| Capa | Objeto | Granularidad |
|---|---|---|
| Staging | `stg_*` (9) | La de cada CSV procesado |
| Core | `dim_date` | Día natural (`date_key` = `YYYY-MM-DD`) |
| Core | `dim_customer` | Registro de cliente asociado a un pedido (`customer_id`); no es una persona |
| Core | `dim_customer_person` | Persona (`customer_unique_id`), sin ubicación |
| Core | `dim_seller`, `dim_product`, `dim_geolocation` | Vendedor, producto, código postal |
| Core | `fact_orders` | Pedido |
| Core | `fact_order_items` | Artículo (`order_id` + `order_item_id`) |
| Core | `fact_payments` | Registro de pago (`order_id` + `payment_sequential`) |
| Core | `fact_reviews` | Valoración (`review_id` + `order_id`) |
| Marts | `vw_items_by_order`, `vw_payments_by_order`, `vw_order_summary` | Pedido |
| Marts | `vw_customer_summary` | Persona con pedidos entregados |
| Marts | `mart_monthly_kpis` | Mes de compra del periodo de tendencias |
| Marts | `mart_logistics_populations` | Población (A, G′, G, E) |
| Marts | `mart_cohort_retention` | Cohorte × meses desde la primera compra |
| Marts | `mart_category_performance` | Categoría |
| Marts | `mart_seller_performance` | Vendedor con ventas entregadas |
| Marts | `mart_route_logistics` | Estado del vendedor × estado del cliente |
| Marts | `mart_satisfaction_by_delivery` | Resultado de la entrega × momento de la valoración × plazo al responder |
| Exportación | `vw_fact_orders_export` | Pedido: `fact_orders` + 10 atributos validados de `vw_order_summary` |

**Exportación de `fact_orders` (Fase 6, decisión D1).** `fact_orders.csv` se genera desde `vw_fact_orders_export`, no desde la tabla. La vista selecciona de `vw_order_summary`, que tiene una fila por pedido, sin JOIN adicionales:
- las 34 columnas de la tabla `fact_orders`, sin transformar;
- 10 atributos ya validados, sin recalcularlos: `items_count`, `sellers_count`, `is_single_seller`, `shipping_scope`, `distance_km`, `distance_band`, `distance_band_order`, `review_timing`, `promise_status_at_answer` y `main_payment_type`.

La tabla `fact_orders` del core no cambia, y la exportación sigue sin importes (D2). La correspondencia entre cada archivo y su origen está en `POWER_BI_EXPORTS` (`src/sql_database.py`).

**Relaciones para Power BI.** Todas son de filtro único y activas; no hay relaciones bidireccionales.

| # | Lado 1 | Lado * | Columnas |
|---|---|---|---|
| R1 | `dim_date` | `fact_orders` | `date_key` → `purchase_date_key` |
| R2 | `dim_customer_person` | `fact_orders` | `customer_unique_id` |
| R3 | `fact_orders` | `fact_order_items` | `order_id` |
| R4 | `fact_orders` | `fact_payments` | `order_id` |
| R5 | `fact_orders` | `fact_reviews` | `order_id` |
| R6 | `dim_product` | `fact_order_items` | `product_id` |
| R7 | `dim_seller` | `fact_order_items` | `seller_id` |

## Convenciones

- **Nombres y comentarios:** palabras clave en mayúsculas, y nombres en inglés y en `snake_case`. Los comentarios están en español.
- **Cabecera de cada consulta:** pregunta, granularidad, población, denominador, tratamiento de nulos y técnicas.
- **Fechas:** se guardan como texto ISO `YYYY-MM-DD HH:MM:SS`, de modo que la comparación de texto equivale a la cronológica. Los días naturales se calculan con `julianday(date(…))`.
- **Booleanos:** se guardan como `INTEGER` 0 / 1.
- **Nulos:** los valores no evaluables se conservan como `NULL`. Ejemplos: `is_late_delivery` fuera de A, `is_repeat_customer` sin pedidos entregados, `distance_km` sin vendedor único o sin coordenadas. Cada uso de `COALESCE` está comentado: o es un recuento real igual a 0, o es una etiqueta de agrupación.
- **Proporciones:** se multiplica siempre por `1.0` o `100.0`, para evitar la división entera.
- **Redondeo:** los valores se guardan sin redondear y solo se redondean al presentarlos.
- **Medianas:** se calculan con `ROW_NUMBER()` y `COUNT() OVER`. Cuando el número de filas es par, se toma la media de los dos valores centrales, como hace pandas. No se calculan otros percentiles.
- **Rankings por importe:**
  - Se ordenan por `ROUND(importe, 2)`, es decir, por BRL al céntimo. Las posiciones se calculan con `RANK()`, así que los empatados comparten posición.
  - Los acumulados de Pareto usan `RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`, así que los empatados comparten acumulado.
  - No se desempata por identificadores.
  - El redondeo solo se aplica al campo de ordenación: los importes y los KPI conservan su valor original.
- **Rankings de rendimiento de vendedores** (q4_3b y q4_3c):
  - Solo incluyen vendedores con al menos 50 observaciones en el denominador de la métrica ordenada: 50 pedidos de G′ con un único vendedor para la puntualidad, y 50 valoraciones para la satisfacción.
  - El umbral está declarado en una CTE `parameters`.
  - No se aplica en `mart_seller_performance` ni en la concentración de ingresos (q4_2), que usan a todos los vendedores con ventas entregadas.
- **Asociaciones:** las comparaciones por ruta, ámbito del envío y distancia son descriptivas y no se interpretan como relaciones causales.

## Funciones propias del dialecto SQLite

| Función | Uso | Alternativa en otros motores |
|---|---|---|
| `julianday`, `date`, `strftime` | Días naturales, meses, cohortes | `DATE_DIFF`, `DATE_TRUNC`, `EXTRACT` |
| `group_concat(x, ' + ' ORDER BY x)` | Combinaciones de métodos de pago | `STRING_AGG(x, ' + ' ORDER BY x)` |
| `printf('%02d', n)` | Etiquetas de cuotas | `LPAD` / `FORMAT` |
| `MIN(a, b)` / `MAX(a, b)` escalares | Recorte de Haversine a [0, 1] | `LEAST` / `GREATEST` |
| Tablas `STRICT` | Tipos estrictos en staging y core | Tipos nativos del motor |
| `CTE … AS MATERIALIZED` | Evitar que una vista se recalcule varias veces | Sintaxis similar en PostgreSQL |

Las funciones matemáticas (`sqrt`, `sin`, `cos`, `asin`, `radians`) dependen de cómo se haya compilado SQLite. Si faltan, `src/sql_database.py` las registra desde el módulo estándar `math` en cada conexión. Esas funciones registradas no existen fuera de Python, pero las exportaciones a CSV no dependen de ellas.
