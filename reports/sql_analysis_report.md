# Informe de SQL Analysis & Analytical Data Modeling (Fase 5)

**Proyecto:** Brazilian E-Commerce Business Performance & Customer Analytics
**Notebook:** [`notebooks/05_sql_analysis.ipynb`](../notebooks/05_sql_analysis.ipynb)
**SQL:** [`sql/`](../sql/), con su [`README`](../sql/README.md)
**Módulo:** [`src/sql_database.py`](../src/sql_database.py) (nuevo)
**Datos de entrada:** los 9 datasets limpios de `data/processed/`, que no se modifican
**Salidas (no versionadas):**
- `data/analytics/olist_analytics.db`
- `data/analytics/exports/*.csv`

---

## 1. Resumen

- **Qué se ha construido:** una capa analítica en SQLite con tres capas:
  - staging: 9 tablas;
  - core: 10 tablas físicas, con claves primarias, claves foráneas e índices;
  - marts: 4 vistas base y 7 marts.
- **Consultas:** 52 consultas de negocio, organizadas en seis bloques.
- **Exportación:** 15 fuentes para Power BI en CSV.
- **Reconstrucción:** se reconstruye desde cero con una sola llamada (`build_database`). Es idempotente y las exportaciones son idénticas byte a byte entre construcciones.
- **Dependencias:** no se ha instalado ninguna. SQLite (3.50.4), `csv` y `math` forman parte de la biblioteca estándar de Python.
- **Validación:** las 18 validaciones del plan (V01-V18) y 20 conciliaciones adicionales (C01-C20) se superan sin discrepancias. En total son 518 comprobaciones individuales. Con la ampliación de la exportación de `fact_orders` (Fase 6, D1; sección 13) se añade C21, y el total pasa a 599 comprobaciones.
- **Ejecución:** el notebook 05 se ejecuta completo desde un estado limpio (sin base de datos ni exportaciones previas) y sin errores. En la última ejecución tardó 26 minutos en el equipo de desarrollo; el tiempo depende de la memoria libre del equipo (sección 12.6).

Las cifras de control de la Fase 4 se reproducen exactamente:

| Cifra de control | Fase 4 (Python) | Fase 5 (SQLite) | Comparación |
|---|---:|---:|---|
| Pedidos entregados / Gross Sales Value | 96.478 / 15.419.773,75 BRL | 96.478 / 15.419.773,75 BRL | Exacta; importes con tolerancia de 1e-6 |
| G′: tardías / entregas | 6.533 / 96.386 (6,78 %) | 6.533 / 96.386 | Pertenencia por `order_id`: 0 discrepancias |
| A, G y E | 96.470, 95.082 y 94.786 | Iguales | Pertenencia por `order_id`: 0 discrepancias |
| Picos / resto / 2016 | 3.158 / 20.846 · 3.372 / 75.277 · 3 / 263 | Iguales | Recuentos e intervalos de Wilson (tolerancia de 1e-9) |
| Recurrentes / otro día / mismo día | 2.801 / 1.972 / 829 | Iguales | Conjuntos de personas: 0 discrepancias |
| Grupos de satisfacción | 89.263 (4,29) · 1.907 (3,72) · 4.430 (1,63) | Iguales | Pertenencia por `order_id`: 0 discrepancias |
| Medianas en E | 10 y 24 días | 10 y 24 días | Iguales |
| Pagos con tarjeta a plazos | 66,85 % | 66,85 % | 51.338 / 76.793 |
| Artículos enviados a otro estado | 70.331 / 110.197 (63,82 %) | Iguales | Conjunto de artículos: 0 discrepancias |
| Personas por estado (suma) / SP | 96.136 / 40.302 | Iguales | Misma granularidad y denominador |

---

## 2. Decisiones aprobadas que se aplican

| Ámbito | Decisión |
|---|---|
| Motor | SQLite, sin dependencias nuevas. Mediana con funciones de ventana; sin percentil 95 |
| Arquitectura | Staging → core (estrella) → marts. Core en tablas físicas; marts en vistas |
| Ubicación | Base de datos y exportaciones en `data/analytics/`. `*.db` se añade a `.gitignore`; los CSV ya estaban excluidos por la regla `*.csv` |
| Power BI | Exportación a CSV. Modelo de relaciones R1-R7 |
| Ingresos (D2) | Siempre desde `fact_order_items`, sobre pedidos `delivered`. `fact_orders` no tiene importes |
| Pagos | Se agregan por pedido (`vw_payments_by_order`) antes de cualquier JOIN |
| Puntualidad | G′ es la principal (expresión aprobada, reproducida pedido a pedido); G, sensibilidad; A, referencia |
| Duraciones | Población E |
| Clientes | Persona = `customer_unique_id`. `dim_customer_person` (96.096 personas) es la dimensión del modelo. `dim_customer` (registro de cliente por pedido) queda interna |
| Ubicación del cliente | En `fact_orders`, por pedido. No se asigna una sola ubicación a cada persona |
| Recurrencia y cohortes | Pedidos entregados; días naturales; `cohort_month` = mes del primer pedido entregado |
| Vendedores y rutas | Logística y satisfacción solo en pedidos con un único vendedor |
| Nulos | Se conservan los no evaluables. `COALESCE` solo en las reglas de G′, en recuentos reales iguales a 0 y en etiquetas de agrupación, siempre comentado |

---

## 3. Arquitectura implementada

### 3.1. Archivos

| Archivo | Función |
|---|---|
| `sql/00_setup/00_checks.sql` | Versión de SQLite (≥ 3.44.0), funciones matemáticas y claves foráneas |
| `sql/00_setup/01_drop_objects.sql` | Elimina todos los objetos en orden inverso de dependencias |
| `sql/01_staging/01_create_staging.sql` | DDL de las 9 tablas `stg_*` (`STRICT`, con `CHECK` de formato de fechas, booleanos y códigos postales) |
| `sql/02_core/01` a `11` | Dimensiones, hechos e índices |
| `sql/03_marts/01` a `11` | 4 vistas base y 7 marts |
| `sql/04_analysis/01` a `06` | 52 consultas de negocio con nombre |
| `sql/05_validation/01` a `03` | Consultas de validación con formato `check_name / expected_value / actual_value` |
| `src/sql_database.py` | Construcción, carga de staging, consultas con nombre, exportación y utilidades de comparación |
| `notebooks/05_sql_analysis.ipynb` | Construcción por bloques, resultados y todas las validaciones |

### 3.2. Flujo de construcción

1. `open_database(fresh=True)` elimina la base de datos anterior y activa `PRAGMA foreign_keys = ON`.
2. `check_environment` ejecuta `00_checks.sql`. Si faltara alguna función matemática, la registraría desde el módulo estándar `math`.
3. Se ejecutan `01_drop_objects.sql` y el DDL de staging.
4. `load_staging` inserta los datasets cargados con `load_processed_datasets`:
   - fechas como texto ISO de 19 caracteres;
   - booleanos como 0 / 1;
   - `NULL` sin imputar.

   Además, exige que las columnas coincidan con el DDL.
5. Se ejecutan los scripts del core, las vistas base y los marts. SQLite valida las claves foráneas en cada `INSERT`.

`build_database(fresh=False)` repite todo el proceso sobre el archivo existente sin duplicar datos (validación C20).

---

## 4. Tablas, vistas y marts

### 4.1. Staging (9 tablas físicas)

Es una copia 1:1 de los CSV procesados, con los mismos nombres de columna:

| Tabla | Filas | Clave primaria |
|---|---:|---|
| `stg_orders` | 99.441 | `order_id` |
| `stg_order_items` | 112.650 | `order_id` + `order_item_id` |
| `stg_order_payments` | 103.886 | `order_id` + `payment_sequential` |
| `stg_order_reviews` | 99.224 | `review_id` + `order_id` |
| `stg_customers` | 99.441 | `customer_id` |
| `stg_sellers` | 3.095 | `seller_id` |
| `stg_products` | 32.951 | `product_id` |
| `stg_product_category_name_translation` | 73 | `product_category_name` |
| `stg_geolocation` | 19.015 | `geolocation_zip_code_prefix` |

### 4.2. Core (10 tablas físicas)

| Tabla | Granularidad | Filas | Claves foráneas | Notas |
|---|---|---:|---|---|
| `dim_date` | Día natural | 800 | — | 2016-09-04 a 2018-11-12; rango calculado desde los datos con una CTE recursiva |
| `dim_customer` | Registro de cliente asociado a un pedido | 99.441 | — | Interna; no es una persona. 279 registros sin coordenadas |
| `dim_customer_person` | Persona (`customer_unique_id`) | 96.096 | — | Recurrencia y cohorte; sin ubicación. 2.738 personas sin pedidos entregados, con recurrencia `NULL` |
| `dim_seller` | Vendedor | 3.095 | — | 7 vendedores sin coordenadas; 1 con ciudad desconocida |
| `dim_product` | Producto | 32.951 | — | `category_label` ('unknown' en 610 productos sin categoría); categorías `_2` separadas |
| `dim_geolocation` | Código postal | 19.015 | — | Solo de referencia |
| `fact_orders` | Pedido | 99.441 | `customer_id`, `customer_unique_id`, `purchase_date_key` | Ubicación del cliente por pedido, 3 reglas, `in_population_a / g_prime / g / e` |
| `fact_order_items` | Artículo | 112.650 | `order_id`, `product_id`, `seller_id` | Única fuente de ingresos |
| `fact_payments` | Registro de pago | 103.886 | `order_id` | — |
| `fact_reviews` | Valoración | 99.224 | `order_id` | 98.673 valoraciones más recientes (D5) |

### 4.3. Vistas base, marts y vista de exportación (12 vistas)

| Vista | Granularidad | Filas |
|---|---|---:|
| `vw_items_by_order` | Pedido con artículos | 98.666 |
| `vw_payments_by_order` | Pedido con pagos | 99.440 |
| `vw_order_summary` | Pedido | 99.441 |
| `vw_customer_summary` | Persona con pedidos entregados | 93.358 |
| `mart_monthly_kpis` | Mes de compra (2017-01 a 2018-08) | 20 |
| `mart_logistics_populations` | Población (A, G′, G, E) | 4 |
| `mart_cohort_retention` | Cohorte × meses desde la primera compra | 278 |
| `mart_category_performance` | Categoría | 74 |
| `mart_seller_performance` | Vendedor con ventas entregadas | 2.970 |
| `mart_route_logistics` | Estado del vendedor × estado del cliente | 408 |
| `mart_satisfaction_by_delivery` | Resultado de la entrega × momento de la valoración × plazo al responder | 12 |
| `vw_fact_orders_export` (Fase 6, D1; sección 13) | Pedido: fuente de `fact_orders.csv` | 99.441 |

---

## 5. Consultas desarrolladas y resultados principales

Cada consulta tiene una cabecera con la pregunta, la granularidad, la población, el denominador, el tratamiento de nulos y las técnicas. Las consultas que alimentan un mart leen de él, para no duplicar la lógica.

### 5.1. Business Performance (`01_business_performance.sql`, 7 consultas)

- **KPIs de D2:** 96.478 pedidos entregados.
  - Product Revenue: 13.221.498,11 BRL.
  - Freight Revenue: 2.198.275,64 BRL.
  - Gross Sales Value: 15.419.773,75 BRL.
  - AOV: 137,04 BRL de producto y 159,83 BRL en total.
- **Interanual (enero-agosto de 2018 frente a 2017):**
  - pedidos: +135,1 %;
  - Gross Sales Value: +143,4 %;
  - AOV total: +1,4 %.
- **Concentración:** el 10 % de pedidos de mayor importe concentra el 38,05 % de los ingresos.
- **Técnicas:** `FILTER`, `LAG`, `SUM() OVER`, media móvil con `ROWS BETWEEN 2 PRECEDING` (`NULL` mientras la ventana está incompleta), `ROW_NUMBER`.

### 5.2. Customer Analytics (`02_customer_analytics.sql`, 8 consultas)

- **Recurrencia según la definición:**
  - todos los estados del pedido (Fase 2): 2.997 recurrentes;
  - solo pedidos entregados (Fase 4): 2.801, el 3,00 %.
- **Recompra:**
  - el 29,60 % de los recurrentes repite el mismo día natural;
  - la recompra en otro día natural es el 2,11 % de las personas;
  - la mediana hasta la segunda compra es de 29 días.
- **Retención por cohortes** (nueva; metodología en la sección 12.1): la retención media ponderada es del 0,48 % al mes siguiente de la primera compra (420 / 86.950 personas) y del 0,17 % a los 12 meses (36 / 21.401). Es coherente con la baja recurrencia: el crecimiento procede casi por completo de clientes nuevos.
- **Deciles de gasto:** el decil superior concentra el 38,25 % del gasto.
- **Gasto por tipo de cliente:** el gasto mediano de un recurrente es de 225,55 BRL, frente a 105,38 BRL en compra única.
- **Técnicas:** `COUNT(DISTINCT)`, `HAVING`, aritmética de meses, pivotado condicional con `MAX(CASE …)`, `NTILE(10)`.

### 5.3. Product & Category (`03_product_category.sql`, 7 consultas)

- **Categorías:** 74 categorías con ventas.
  - Las 10 primeras concentran el 62,43 % del Product Revenue.
  - Con 18 categorías (el 24 %) se alcanza el 80 %.
- **Volumen frente a valor:**
  - `watches_gifts` es la 2.ª categoría por ingresos y la 7.ª por artículos;
  - `bed_bath_table` es la 1.ª por artículos y la 3.ª por ingresos.
- **Flete:** la mediana del ratio flete / precio pasa de 0,73 en los artículos de 0-25 BRL a 0,03 en los de más de 1.000 BRL. El 3,64 % de los artículos paga más de flete que de precio.
- **Top 3 productos por categoría:** para las 10 categorías con más ingresos. A igualdad de unidades, ordena por el importe al céntimo; no hay empates exactos ni dentro del top 3 ni en el corte (sección 12.5).
- **Técnicas:** `RANK` sobre el importe al céntimo, Pareto con `SUM() OVER (ORDER BY … RANGE …)`, mediana particionada, `ROW_NUMBER() OVER (PARTITION BY)` filtrado en una subconsulta.

### 5.4. Seller & Geographic (`04_seller_geographic.sql`, 13 consultas)

- **Peso de SP:** concentra el 41,92 % de las personas por estado (40.302 de 96.136), el 59,74 % de los vendedores y el 37,42 % del Gross Sales Value.
- **Concentración de vendedores** (universo: los 2.970 vendedores con ventas entregadas, sin umbral mínimo; sección 12.2):
  - 2.970 de los 3.095 vendedores tienen ventas entregadas;
  - el 10 % superior (297 vendedores) genera el 67,11 % del Product Revenue;
  - 533 vendedores (el 17,95 %) concentran el 80 %.
- **Rankings de rendimiento de vendedores:** solo representan a los vendedores que cumplen el umbral aprobado sobre el denominador de la métrica ordenada.
  - **Puntualidad:** 415 vendedores con al menos 50 pedidos de G′ con un único vendedor, que cubren el 75,2 % de esos pedidos. La peor tasa de retraso es del 30,6 % (22 de 72; Wilson [21,1 %; 42,0 %]).
  - **Satisfacción:** 411 vendedores con al menos 50 valoraciones, que cubren el 75,0 % de esas valoraciones. La peor nota media es de 2,39, sobre 105 valoraciones.
- **Rutas** (pedidos con un único vendedor; asociación descriptiva, sección 12.3):
  - SP → SP concentra 30.318 pedidos, con un 4,71 % de retrasos y una mediana de 7 días;
  - SP → RJ, 8.048 pedidos, con un 14,26 % de retrasos.
  - Flete medio por pedido: 26,55 BRL entre estados (60.964 pedidos) frente a 15,19 BRL dentro del mismo estado (34.239).
- **Distancia** (asociación descriptiva, sección 12.4): la tasa de retraso en G′ sube del 4,46 % (518 / 11.602, de 0 a 50 km) al 12,08 % (673 / 5.573, más de 2.000 km). La mediana del plazo en E pasa de 5 a 18 días. 471 pedidos sin coordenadas se muestran en una fila aparte.
- **Ámbito del envío:**
  - por artículo, 70.331 / 110.197 = 63,82 %;
  - por envío (pedido × vendedor), 62.633 / 97.819 = 64,03 %. Es una consulta separada y con su propia etiqueta.
- **Técnicas:** varias CTEs, `UNION`, `LEFT JOIN`, ventanas acumuladas, filtro por volumen mínimo, Haversine (`sin`, `cos`, `asin`, `sqrt`, `radians`), cambio de granularidad con `SELECT DISTINCT`.

### 5.5. Payments & Logistics (`05_payments_logistics.sql`, 11 consultas)

- **Métodos de pago:**
  - la tarjeta de crédito supone el 73,92 % de los registros y el 78,34 % del importe;
  - el 97,02 % de los pedidos tiene un único registro de pago;
  - la combinación más frecuente en los pedidos con varios registros es `credit_card + voucher` (75,82 %).
- **Cuotas:** el 66,85 % de los pagos con tarjeta se hace a plazos, con una mediana de 3 cuotas. Se excluyen solo aquí los 2 registros con cuotas no válidas.
- **Sensibilidad de la puntualidad:**

  | Población | Tasa | IC 95 % (Wilson) |
  |---|---:|---:|
  | A | 6,77 % | — |
  | G′ | 6,78 % | [6,62 %; 6,94 %] |
  | G | 6,85 % | — |
  | E | 6,56 % | — |

- **Picos frente al resto del periodo de tendencias:** 15,15 % [14,67 %; 15,64 %] frente a 4,48 % [4,33 %; 4,63 %]. Los 263 pedidos de 2016 se muestran para conciliar con el total.
- **Etapas (medianas en E):**
  - compra → aprobación: 0,34 horas;
  - aprobación → transportista: 1,85 días;
  - transportista → cliente: 7,10 días.
- **Técnicas:** `group_concat` ordenado, `printf`, agregación condicional, `UNION ALL` a formato largo, `julianday`, intervalo de Wilson con `sqrt`.

### 5.6. Customer Satisfaction (`06_customer_satisfaction.sql`, 9 consultas)

- **Valoraciones:** nota media de 4,09; el 57,77 % son de 5 estrellas y el 11,52 % de 1 estrella.
- **Momento de la valoración:**
  - entregas puntuales valoradas después de la entrega: 4,29;
  - tardías valoradas después: 3,72;
  - tardías valoradas antes de recibir el pedido y con el plazo ya vencido: 1,63, con un 71,44 % de notas de 1 estrella.
- **Retraso (E, valoradas después de la entrega):** la nota media baja de 4,32 (15 días o más de adelanto) a 2,73 (más de 14 días de retraso).
- **Pedidos con varios vendedores:**
  - nota de 2,86 frente a 4,21 en los pedidos de un vendedor con 1 artículo;
  - su tasa de retraso es menor (0,95 %), así que la diferencia no la explica la puntualidad;
  - se mantiene en las entregas puntuales valoradas después de la entrega (2,86 frente a 4,31).
- **Limitaciones:** selección retrospectiva y uso de información futura respecto al momento de la valoración. Los grupos describen, no explican.
- **Técnicas:** `CASE` sobre fechas, tramos con `CASE`, mediana particionada, `LAG`.

---

## 6. Estado de las validaciones

| ID | Validación | Resultado |
|---|---|---|
| V01 | Staging = CSV procesados: filas, nulos, valores distintos y sumas por columna | ✅ 9 tablas, 76 columnas |
| V02 | Unicidad de claves primarias, recuentos del core y cobertura de `dim_date` | ✅ 0 duplicados; recuentos iguales a la fuente; `dim_date` continua |
| V03 | Integridad referencial | ✅ 0 huérfanos; `PRAGMA foreign_key_check` vacío |
| V04 | Granularidad de las vistas, sin multiplicar filas ni importes | ✅ Importes iguales en céntimos |
| V05 | Pertenencia a A, G′, G, E y a las 3 reglas por `order_id` | ✅ 0 discrepancias en 99.441 pedidos |
| V06 | `is_late_delivery` por `order_id` dentro de G′ | ✅ 0 discrepancias (6.533 / 96.386) |
| V07 | KPIs de D2, evolución mensual, interanual, estados y tramos de importe | ✅ |
| V08 | Puntualidad G′ por mes, picos, estado, distancia y ámbito; conciliación con cada población | ✅ Recuentos exactos; Wilson con tolerancia de 1e-9 |
| V09 | Medianas: plazos y etapas en E, mensuales, por estado, por tramo de distancia y por método de pago | ✅ Incluye 10 y 24 días |
| V10 | Recurrencia por persona: conjuntos, `cohort_month`, `days_to_second_purchase` y gasto | ✅ 2.801 / 1.972 / 829 |
| V11 | `main_payment_type`, `is_review_answered_before_delivery` y agregados por pedido | ✅ 0 discrepancias |
| V12 | Tres grupos de satisfacción (recuentos, medias, % de 1 estrella y pertenencia) y cuotas | ✅ 89.263 / 1.907 / 4.430; 66,85 % |
| V13 | Ingresos y métricas por categoría y por estado | ✅ Tolerancia de 1e-6 |
| V14 | SHA-256 de los 9 CSV procesados antes y después | ✅ Idénticos |
| V15 | Artículos enviados a otro estado, por artículo | ✅ 70.331 / 110.197; mismo conjunto de artículos |
| V16 | Distancia y tramo por pedido | ✅ Diferencia máxima de 9,1e-13 km; 94.661 pedidos con distancia y 471 sin ella |
| V17 | Integridad de `dim_customer_person` | ✅ 96.096 personas; 0 huérfanos; sumas 99.441 y 96.478 |
| V18 | Métricas por estado del cliente (granularidad y denominadores de la Fase 4) y ubicación por pedido | ✅ 96.136 / SP 40.302; 0 discrepancias de ubicación |

**Conciliación adicional** (consultas sin validación propia en el plan):

| ID | Qué se compara |
|---|---|
| C01-C05 | Personas, recurrencia, pedidos por persona, clientes nuevos y recurrentes por mes, cohortes (recalculadas en pandas), deciles y gasto por tipo |
| C06-C07 | Tramos de precio y flete; top 3 productos por categoría |
| C08-C10 | Mart de vendedores (recalculado en pandas), Pareto de vendedores y matriz de rutas |
| C11-C14 | Métodos de pago, combinaciones, cuotas, sensibilidad de poblaciones, resultados de la entrega |
| C15-C16 | Tablas de satisfacción (q6_1 a q6_6) y meses fuera del periodo de tendencias |
| C17 | Granularidad de los 7 marts |
| C18 | Exportaciones: filas, columnas, archivos y exclusiones |
| C19 | Relaciones R1-R7 sobre los CSV exportados |
| C20 | Reconstrucción idempotente y exportaciones idénticas |

---

## 7. Reconciliación de SQL con Python y con la Fase 4

- **Referencias independientes:** las referencias de Python se recalculan en el notebook 05 con las funciones de `src/`:
  - `build_order_analysis_table` y `build_item_analysis_table`;
  - `build_logistics_populations` y `build_date_sequence_flags`;
  - `summarize_late_rate`, `compute_commercial_kpis`, `haversine_km` y `top_share`.

  Se replica la lógica del notebook 04, que no se ha modificado.
- **Pertenencia por clave:** donde el plan lo exigía, se comparan conjuntos de claves y no solo totales:
  - `order_id` en V05, V06, V11, V12 y V16;
  - `customer_unique_id` en V10;
  - (`order_id`, `order_item_id`) en V15.
- **Importes y medias:** se comparan sin redondear, con una tolerancia de 1e-6 (1e-9 en tasas, intervalos y medias de notas). Las cifras publicadas en la Fase 4 con dos decimales se comparan redondeando el resultado SQL solo para la comparación.
- **Conciliación con el total de cada población:** cada tabla de puntualidad concilia con su población, y los pedidos excluidos se muestran:

  | Tabla | Población | Pedidos excluidos |
  |---|---|---|
  | Mensual | G′ ∩ periodo de tendencias | 263 pedidos de 2016 |
  | Picos + resto + 2016 | G′ completa | — |
  | Por estado | G′ completa | — |
  | Por distancia | G′ ∩ un vendedor | 1.254 pedidos con varios vendedores; 471 sin distancia, en una fila aparte |
  | Por ámbito | G′ ∩ un vendedor | 1.254 pedidos con varios vendedores |
  | Rutas | G′ ∩ un vendedor | 1.254 pedidos con varios vendedores |

- **Reconciliación de los KPI mensuales:** la suma mensual de `mart_monthly_kpis` más los meses fuera del periodo (q1_2b) es igual al total histórico, en pedidos y en Gross Sales Value.
- **Sin ajustes artificiales:** no se ha ajustado ningún resultado para que coincida. Las únicas diferencias numéricas son errores de coma flotante del orden de 1e-12.

---

## 8. Integridad de los datos y hashes

- **Datos de entrada:** los 9 CSV procesados tienen el mismo SHA-256 antes y después de la implementación. Se ha comprobado de dos formas:
  - con `sha256sum`, antes de empezar y al terminar;
  - dentro del notebook (V14).
- **Archivos originales:** no se han modificado los CSV originales ni los procesados, los notebooks 01-04, los módulos `data_loading.py`, `data_quality.py`, `data_cleaning.py` y `eda.py`, ni los informes anteriores.
- **Reproducibilidad (C20):**
  - una segunda construcción sobre el archivo existente (`fresh=False`) produce exactamente las mismas filas en todas las tablas y vistas;
  - las 15 exportaciones tienen el mismo SHA-256 en las dos construcciones.

| CSV procesado | SHA-256 (inicio = final) |
|---|---|
| customers_clean.csv | `cd2f5b4b4051919d6c872a2ddfe2bb5d8e6088efa3b59403bb9643bfeab2d221` |
| geolocation_clean.csv | `3461b872d486dc036501f66b565b00f79b09995b71e80d0d354bb5b62717b887` |
| order_items_clean.csv | `5d5dd76a0d4891049de972984093673fb72beef2915dd22223452f3d63f86a1e` |
| order_payments_clean.csv | `d8aacd6bd577dff39736ccdb40a6213769a5efa522abce087abc792df0e74e9f` |
| order_reviews_clean.csv | `08c81c08e29f61ca909df49d0c13cf9cb23f977fa70bbbf66a36e963a524edfa` |
| orders_clean.csv | `91db27c11513f06e6dd3dc4dfb5e19888356fb82cc8c6e521aad18cdd351f276` |
| product_category_name_translation_clean.csv | `d90b5f355e722cc2a264ec3df8cb14e2d397b4bd2238c9b75305464a3fb7a5ce` |
| products_clean.csv | `0fe394787d17044eafedde0092a0fdaa53203845d1c89066b49e0818c313174b` |
| sellers_clean.csv | `a5415605928d64ef3a93534aad65a7d5848a514a59c37e6ff4db6087cd85453c` |

---

## 9. Exportaciones para Power BI

Las 15 fuentes se exportan a `data/analytics/exports/` en UTF-8 con BOM, ordenadas por su clave, con `NULL` como campo vacío y los enteros sin decimales.

| Fuente | Tipo | Filas | Clave |
|---|---|---:|---|
| `dim_date` | Dimensión | 800 | `date_key` |
| `dim_customer_person` | Dimensión | 96.096 | `customer_unique_id` |
| `dim_seller` | Dimensión | 3.095 | `seller_id` |
| `dim_product` | Dimensión | 32.951 | `product_id` |
| `fact_orders` | Hecho (desde `vw_fact_orders_export`: 34 columnas de la tabla + 10 atributos de pedido; sección 13) | 99.441 | `order_id` |
| `fact_order_items` | Hecho | 112.650 | `order_id` + `order_item_id` |
| `fact_payments` | Hecho | 103.886 | `order_id` + `payment_sequential` |
| `fact_reviews` | Hecho (sin textos de comentarios) | 99.224 | `review_id` + `order_id` |
| 7 `mart_*` | Tablas desconectadas | 4-2.970 | Ver la sección 4.3 |

**Fuentes no exportadas:**
- `stg_*`;
- `dim_customer`: es el registro de cliente por pedido, con relación 1:1 con `fact_orders`; la dimensión del modelo es `dim_customer_person`;
- `dim_geolocation`: sus coordenadas ya están en `fact_orders` y `dim_seller`.

**Relaciones R1-R7**, comprobadas sobre los CSV exportados (C19): el lado 1 es único y el lado * no tiene huérfanos ni claves vacías.

| # | Lado 1 | Lado * | Columnas | Cardinalidad | Filtro |
|---|---|---|---|---|---|
| R1 | `dim_date` | `fact_orders` | `date_key` → `purchase_date_key` | 1:* | Único, activa |
| R2 | `dim_customer_person` | `fact_orders` | `customer_unique_id` | 1:* (96.096 → 99.441) | Único, activa |
| R3 | `fact_orders` | `fact_order_items` | `order_id` | 1:* | Único, activa |
| R4 | `fact_orders` | `fact_payments` | `order_id` | 1:* | Único, activa |
| R5 | `fact_orders` | `fact_reviews` | `order_id` | 1:* | Único, activa |
| R6 | `dim_product` | `fact_order_items` | `product_id` | 1:* | Único, activa |
| R7 | `dim_seller` | `fact_order_items` | `seller_id` | 1:* | Único, activa |

**Notas para la Fase 6:**
- Las personas en un contexto se cuentan con `DISTINCTCOUNT(fact_orders[customer_unique_id])`.
- Los filtros de producto y vendedor no se propagan a los pedidos ni a los pagos; requieren medidas específicas.
- Las valoraciones deben filtrar `is_latest_review = 1`.
- Las tasas de puntualidad filtran `in_population_g_prime = 1`, y las duraciones `in_population_e = 1`.

---

## 10. Dependencias

No se ha instalado ninguna dependencia y `requirements.txt` no cambia. SQLite 3.50.4, `sqlite3`, `csv`, `math` y `time` forman parte de la biblioteca estándar. Las cinco funciones matemáticas son nativas en esta versión, así que no ha hecho falta registrarlas desde Python.

---

## 11. Problemas encontrados, decisiones tomadas y limitaciones

### 11.1. Problemas y cómo se resolvieron

| Problema | Resolución |
|---|---|
| Con `PRAGMA foreign_keys = ON`, eliminar una dimensión antes que los hechos que la referencian falla. Por eso no basta con que cada script haga su propio `DROP` para reconstruir sobre una base de datos existente | Se añade `00_setup/01_drop_objects.sql`, que elimina todo en orden inverso de dependencias. Es un archivo de infraestructura; no cambia la arquitectura |
| `vw_order_summary` tarda de 6 a 10 s en evaluarse, y algunas consultas la recalculaban varias veces (hasta 38 s) | Los marts y las consultas leen de la fuente más ligera suficiente (`fact_orders` + `vw_items_by_order`) y usan CTE `AS MATERIALIZED` cuando reutilizan una fuente. La lógica y los resultados no cambian; se ha comprobado que son idénticos antes y después |
| C08 falló en la primera ejecución completa: `revenue_rank` difería en 4 vendedores. Son **empates reales al céntimo** (por ejemplo, dos vendedores con exactamente 397,80 BRL = 39.780 céntimos). pandas obtenía 397,79999999999995 y 397,80000000000001 y les daba posiciones distintas; SQLite 3.50 suma con un algoritmo compensado (Kahan-Babuška-Neumaier) y los veía iguales | No se forzó la coincidencia con pandas. Los rankings y los órdenes de Pareto por importe se definen sobre el importe redondeado al céntimo (`ROUND(product_revenue, 2)`), en SQL (marts de vendedores y categorías, q3_4 y q4_2) y en la referencia de Python. Así un empate monetario no depende del algoritmo de suma |
| Las consultas por mart dependen de los marts, pero el plan situaba los marts después de las consultas | Los marts contienen la lógica, y las consultas que los alimentan leen de ellos (sin duplicar la lógica). En el notebook, las vistas de los marts se crean al inicio del bloque de consultas y se validan en ese bloque y en el de exportación |

### 11.2. Decisiones de implementación (dentro del plan aprobado)

- **Umbral de los rankings de rendimiento de vendedores (aprobado).** Se aplica sobre el número real de observaciones del denominador de la métrica ordenada:
  - **Puntualidad (q4_3b):** 50 pedidos de G′ con un único vendedor (`single_seller_orders_g_prime`). Quedan 415 vendedores, que cubren el 75,2 % de esos pedidos.
  - **Satisfacción (q4_3c):** 50 valoraciones más recientes de pedidos entregados con un único vendedor (`single_seller_reviews`). Quedan 411 vendedores, que cubren el 75,0 % de esas valoraciones.
  - **Qué representan:** los rankings solo incluyen a los vendedores que cumplen el umbral. El `RANK` se calcula entre ellos, y cada tasa lleva su intervalo de Wilson.
  - **Columnas de contexto:** muestran su propio n (`single_seller_orders_e`, `single_seller_reviews`, `single_seller_orders_g_prime`). El umbral no se exige a esas columnas.
  - **Dónde no se aplica:** ni en `mart_seller_performance` (los 2.970 vendedores con ventas) ni en el análisis de concentración de ingresos (q4_2).
  - Los dos valores están declarados en CTE `parameters`.
- **Rankings por importe (aprobado).** Las posiciones se calculan sobre el importe redondeado a dos decimales (BRL):
  - `RANK()` sobre `ROUND(importe, 2)`, sin desempate por identificador: los empatados comparten posición.
  - El acumulado de Pareto usa un marco `RANGE` sobre el mismo importe, así que los empatados comparten acumulado.
  - El redondeo solo se aplica al campo de ordenación; los importes y los KPI conservan su valor original.
  - Afecta a `mart_seller_performance`, `mart_category_performance`, q3_2, q3_4 y q4_2. La referencia de Python aplica la misma regla.
- **Etiquetas en inglés** (Power BI en inglés): `review_timing`, `promise_status_at_answer`, `shipping_scope`, tramos (`'0-50 km'`, `'15+ days early'`…). Son equivalentes a las etiquetas en español de la Fase 4; la comparación se hace por el orden del tramo.
- **`promise_status_at_answer = 'not_applicable'`** en el mart de satisfacción: es una etiqueta de agrupación para las valoraciones que no se respondieron antes de la entrega, no un valor imputado. En `vw_order_summary` la columna conserva `NULL`.
- **`mart_monthly_kpis`** cubre solo el periodo de tendencias (D1). Los meses incompletos se muestran en q1_2b para conciliar.
- **`mart_cohort_retention`** incluye todas las cohortes (también las de 2016, marcadas con `is_cohort_in_trend_period = 0`), en una rejilla completa hasta 2018-08. Un 0 en `active_customers` es un recuento real.
- **`dim_geolocation`** conserva los nombres de columna originales (`geolocation_*`), según la convención del proyecto.

### 11.3. Limitaciones pendientes

- Las métricas logísticas y de satisfacción por vendedor y por ruta excluyen los 1.254 pedidos de G′ con varios vendedores, porque sus fechas no se pueden atribuir a un vendedor.
- Los pagos no se pueden atribuir a productos ni vendedores: un pago corresponde a un pedido entero.
- La retención por cohortes de los meses finales tiene pocos meses observables, y los pedidos aún no entregados en la fecha de corte pueden infraestimarla (sección 12.1).
- Las diferencias por ruta y por distancia son asociaciones descriptivas. Pueden reflejar factores no observados, como el transportista, el tipo de producto o la región, y no se interpretan como causas.
- La concentración de ingresos (67,11 %) depende del universo: con los 2.970 vendedores con ventas entregadas. Con los 3.095 registrados sería del 68,03 %.
- Si una conexión necesitara registrar las funciones matemáticas desde Python, las vistas que las usan (Haversine y Wilson) no funcionarían al abrir la base de datos con otra herramienta. Las exportaciones CSV no se ven afectadas.
- **Fuera de alcance:** la frase del notebook 04 sobre "las 40 personas con pedidos en dos estados" (son 39 personas y 40 combinaciones persona-estado adicionales) sigue sin corregir. Requiere una autorización independiente.

---

## 12. Auditoría final de la Fase 5

Revisión de los resultados nuevos de la fase antes de su aprobación. Las comprobaciones se hicieron sobre el SQL ejecutado, las salidas del notebook 05 y las exportaciones validadas (recalculadas en pandas).

### 12.1. Retención por cohortes

| Comprobación | Resultado |
|---|---|
| La cohorte es el mes natural del primer pedido **entregado** de cada persona (`customer_unique_id`) | ✅ Coincide en las 93.358 personas. Las 2.738 personas sin pedidos entregados no tienen cohorte (`NULL`) |
| El mes k es el mes natural cohorte + k | ✅ En las 278 filas del mart |
| El denominador de cada k solo incluye cohortes que ya pueden observar ese mes (cohorte + k ≤ 2018-08, último mes con pedidos entregados) | ✅ k = 1: 19 cohortes (2017-01 a 2018-07); k = 12: 8 cohortes (2017-01 a 2017-08). La cohorte 2018-08 solo tiene k = 0 |
| Los meses sin compras cuentan como 0 cuando ya son observables | ✅ 59 de las 255 celdas con k ≥ 1 valen 0 (recuento real); no hay nulos |
| Los porcentajes se calculan sobre personas, no sobre pedidos | ✅ `COUNT(DISTINCT customer_unique_id)` por cohorte y mes |

**Resultados** (cohortes del periodo de tendencias, media ponderada por personas):

| k | Cohortes observables | Personas activas / personas de esas cohortes | Retención |
|---:|---|---:|---:|
| 1 | 2017-01 a 2018-07 (19) | 420 / 86.950 | 0,48 % |
| 2 | 2017-01 a 2018-06 (18) | 273 / 81.001 | 0,34 % |
| 3 | 2017-01 a 2018-05 (17) | 192 / 75.123 | 0,26 % |
| 6 | 2017-01 a 2018-02 (14) | 128 / 55.261 | 0,23 % |
| 12 | 2017-01 a 2017-08 (8) | 36 / 21.401 | 0,17 % |

**Limitaciones:**
- Los meses son naturales: una recompra dentro del mismo mes de la primera compra queda en k = 0 y no cuenta como retención. Hay 1.223 persona-mes con dos o más pedidos entregados.
- El último mes observado (2018-08) tiene un 97,53 % de pedidos entregados en la fecha de corte, frente al 97,89-98,90 % de mayo a julio. La actividad de los meses que caen en 2018-08 puede estar ligeramente infraestimada.
- Las cohortes más recientes se observan durante pocos meses, y la media de los k altos se apoya solo en las cohortes de 2017.

### 12.2. Concentración de vendedores

| Comprobación | Resultado |
|---|---|
| Product Revenue = `SUM(price)` de artículos de pedidos entregados (D2), nunca `payment_value` | ✅ 13.221.498,11 BRL, igual al KPI de D2 |
| Granularidad de vendedor | ✅ 2.970 filas = 2.970 vendedores distintos |
| Universo | Los 2.970 vendedores con al menos un artículo entregado. Los 125 vendedores registrados sin ventas entregadas se cuentan aparte |
| El umbral de 50 observaciones no se aplica a la concentración | ✅ El mart y q4_2 incluyen a los 2.555 vendedores con menos de 50 pedidos de G′ |
| Empates | 169 grupos de vendedores con el mismo importe al céntimo (461 vendedores). No hay ningún empate en los cortes de 297 ni de 533 vendedores |

**Resultados:**
- **10 % superior:** ceil(2.970 × 0,10) = 297 vendedores generan 8.873.076,37 / 13.221.498,11 BRL = **67,11 %**.
- **80 % de los ingresos:** se alcanza con **533 vendedores** (el 17,95 %). El acumulado es del 79,98 % con 532 vendedores y del 80,02 % con 533.
- **Dependencia del universo:** con los 3.095 vendedores registrados, el 10 % serían 310 vendedores y su cuota sería del 68,03 %. El número para el 80 % no cambia, porque los vendedores sin ventas no aportan ingresos.

**Corrección aplicada en esta auditoría.** El acumulado de Pareto (`cumulative_revenue_share_pct`) desempataba por `seller_id`, así que dos vendedores empatados recibían acumulados distintos: hasta 0,056 pp de diferencia dentro de un grupo. Ahora usa un marco `RANGE` sobre el importe al céntimo y los empatados comparten acumulado. q4_2 y q3_2 cuentan el grupo de empate completo al calcular cuántos vendedores o categorías se necesitan para el 80 %. Las cifras publicadas no cambian, porque no hay empates en los cortes.

### 12.3. Comparación de rutas (mismo estado frente a entre estados)

| Comprobación | Resultado |
|---|---|
| Granularidad comparable | ✅ El pedido en los dos grupos. Artículos medios por pedido: 1,12 entre estados y 1,13 en el mismo estado |
| Misma definición de flete | ✅ Flete por pedido = suma del `freight_value` de sus artículos; la media es un ratio de sumas |
| Puntualidad | ✅ G′ con un único vendedor y la definición aprobada (D4) |
| Pedidos con varios vendedores | ✅ Excluidos de los dos grupos por igual: 1.275 pedidos entregados (1.254 en G′) |
| Pedidos sin información geográfica | ✅ Ninguno: todos tienen estado del cliente y del vendedor, así que ninguno se asigna artificialmente |

| Ámbito | Pedidos entregados | Flete total (BRL) | Flete medio por pedido | Tardías / entregas en G′ | Tasa |
|---|---:|---:|---:|---:|---:|
| Entre estados | 60.964 | 1.618.840,27 | **26,55** | 4.961 / 60.954 | **8,14 %** |
| Mismo estado | 34.239 | 519.937,36 | **15,19** | 1.559 / 34.178 | **4,56 %** |

Por artículo, el flete medio es de 23,67 BRL entre estados (68.398 artículos) y de 13,43 BRL en el mismo estado (38.702). Es una **asociación descriptiva**: no demuestra que cruzar de estado cause el mayor flete ni los retrasos.

**Conciliación de las poblaciones de rutas.** Los recuentos se comprobaron pedido a pedido. Las poblaciones son disjuntas: ningún pedido se cuenta dos veces.

| Población | Pedidos | Retrasos |
|---|---:|---:|
| Pedidos entregados | 96.478 | — |
| − con varios vendedores (fuera de rutas) | 1.275 | — |
| = entregados con un único vendedor (base del flete) | 95.203 | — |
| − fuera de G′ por no tener fecha de entrega (`delivered_without_date`, no están en A) | 8 | — (`is_late_delivery` es `NULL`) |
| − fuera de G′ por la regla "entrega antes que la aprobación" | 59 | 1 |
| − fuera de G′ por la regla "entrega antes que el transportista" | 4 | 0 |
| = G′ con un único vendedor (base de la puntualidad) | 95.132 | 6.520 |

Cómo se descomponen las cifras:
- **Los 71 pedidos entre las dos bases** son 63 excluidos por las reglas de G′ que afectan a la fecha de entrega (59 + 4; la regla "entrega antes que la compra" no tiene casos y ningún pedido incumple dos reglas) y 8 sin fecha de entrega.
- **Por ámbito:**
  - entre estados: 60.964 − 60.954 = 10 pedidos (6 por la regla de aprobación, 1 por la del transportista y 3 sin fecha);
  - mismo estado: 34.239 − 34.178 = 61 pedidos (53, 3 y 5).
- **Partición de G′ con un único vendedor:** 60.954 + 34.178 = 95.132 pedidos únicos, todos con estado del cliente y del vendedor. Los retrasos suman 4.961 + 1.559 = 6.520.
- **Retrasos del total de G′:** 6.533 = 6.520 de pedidos con un único vendedor + 13 de los 1.254 pedidos de G′ con varios vendedores.
  - Los 21 pedidos entregados con varios vendedores que quedan fuera de G′ (19 por la regla del transportista y 2 por la de aprobación) ya estaban fuera del análisis de rutas.
  - El único retraso de A que no está en G′ (6.534 − 6.533) es un pedido con un único vendedor del mismo estado, excluido por la regla de aprobación. Cuenta en la base del flete, pero no en la de puntualidad.

Así, el flete medio usa la base de 95.203 pedidos entregados con un único vendedor y la tasa de retrasos usa los 95.132 de G′. La diferencia, de 71 pedidos, se debe únicamente a las exclusiones de G′ aprobadas (D6-D8) y no indica pérdida ni duplicación de pedidos.

### 12.4. Distancia y retrasos

| Comprobación | Resultado |
|---|---|
| Fórmula y coordenadas | ✅ Haversine con las coordenadas medianas por código postal de la Fase 3 y recorte a [0, 1]. Diferencia máxima con la Fase 4: 9,1e-13 km (V16) |
| Solo pedidos con un único vendedor | ✅ G′ con un único vendedor: 95.132 pedidos |
| Pedidos sin coordenadas | ✅ 471 pedidos, fuera de los tramos y en una fila aparte: 259 sin coordenadas del cliente, 213 sin las del vendedor y 1 sin ninguna de las dos |
| Misma definición de retraso y población en todos los tramos | ✅ G′ y D4 |
| Tramos excluyentes y exhaustivos | ✅ Distancias de 0,0 a 3.398,5 km; ningún pedido sin tramo ni ningún valor en un límite exacto; 94.661 + 471 = 95.132 |

| Tramo | Tardías / entregas en G′ | Tasa |
|---|---:|---:|
| 0-50 km | 518 / 11.602 | 4,46 % |
| 50-200 km | 597 / 12.719 | 4,69 % |
| 200-500 km | 1.934 / 29.772 | 6,50 % |
| 500-1.000 km | 1.830 / 25.385 | 7,21 % |
| 1.000-2.000 km | 923 / 9.610 | 9,60 % |
| > 2.000 km | 673 / 5.573 | 12,08 % |
| Sin distancia (fuera de los tramos) | 45 / 471 | — |

Es una **asociación observada**: la tasa de retrasos aumenta con la distancia, pero el análisis no permite atribuirle una relación causal.

### 12.5. Rankings monetarios

| Comprobación | Resultado |
|---|---|
| El redondeo solo se aplica al campo de ordenación | ✅ `ROUND(…, 2)` solo aparece en el `ORDER BY` de `RANK`, `ROW_NUMBER` y de los acumulados. Los importes del mart y los KPI no se redondean |
| Los KPI conservan los valores originales | ✅ V07, V13 y C08 comparan los importes sin redondear con una tolerancia de 1e-6 |
| Empates coherentes entre SQL y Python | ✅ C08 y V13 comparan `revenue_rank` y `cumulative_revenue_share_pct`; C08 comprueba además que los 169 grupos de empate comparten posición y acumulado |
| Sin desempates artificiales por identificador | ✅ `RANK()` y acumulado `RANGE` |

Dónde intervienen todavía identificadores, y por qué no deciden ningún resultado:
- **q3_4:** `product_id` es solo el último criterio de orden. No hay empates exactos ni dentro del top 3 ni en el corte.
- **q2_5 (deciles con `NTILE`):** el orden entre personas empatadas fija en qué decil caen, pero los importes de cada decil no cambian.
- **q4_3b y q4_3c:** el `LIMIT 15` ordena por la métrica y por el volumen, y no hay empate en el puesto 15.

### 12.6. Reproducibilidad y rendimiento

**Investigación de las ejecuciones lentas:**
- **Bloqueos:** descartados. Las consultas de análisis son de solo lectura y no hay transacciones abiertas ni archivos `-journal` / `-wal`. Además, SQLite no se queda esperando ante un bloqueo: Python lanza `database is locked` a los 5 s.
- **Consultas repetidas:** las vistas se recalculan en cada consulta (decisión aprobada: marts como vistas). Por eso la construcción, la validación de granularidad de los marts y la exportación evalúan varias veces `vw_order_summary`. Es un coste conocido y estable, no un bucle.
- **Causa identificada: presión de memoria del equipo:**
  - El equipo tiene 7,7 GB de RAM y, durante la auditoría, entre 0,2 y 0,8 GB libres (89-97 % de carga). Otros programas abiertos ocupan unos 3,4 GB, y Windows comprime memoria (688 MB).
  - El proceso de Python llegó a quedarse con un *working set* de 3-6 MB: avanzaba casi solo por paginación (25 s de CPU en 15 minutos).
  - SQLite usa por defecto una caché de 2 MB y archivos temporales en disco. Cada evaluación de una vista vuelve a leer la base de datos (258 MB) y escribe estructuras temporales, lo que acentúa el efecto.
- **Reproducción:** la lentitud se ha observado dos veces durante la auditoría, pero no tiene una duración reproducible, porque depende del estado de la memoria del equipo en cada momento.
- **Medición:** con la configuración por defecto, `vw_order_summary`, `mart_seller_performance` y `mart_satisfaction_by_delivery` tardan 7,2, 9,7 y 10,5 s. Con `PRAGMA temp_store = MEMORY` y 256 MB de caché tardan 2,2, 4,1 y 4,3 s.

**Decisión:** no se ha cambiado la configuración de SQLite. La causa es del entorno de ejecución, no del código, y la petición de la auditoría excluía cambios preventivos. Si se quiere, se puede añadir en `open_database` (`temp_store = MEMORY` y una caché moderada); no altera ningún resultado. Para ejecutar el notebook 05 se recomienda cerrar aplicaciones que consuman mucha memoria.

**Ejecución limpia tras la auditoría** (sin base de datos ni exportaciones previas):
- El notebook 05 se ejecuta completo sin errores en 26 minutos, con sus 55 celdas de código.
- Se superan las 18 validaciones V01-V18 y las 20 conciliaciones C01-C20, en total 518 comprobaciones: 8 más que antes, por las nuevas comprobaciones de empates en C08 y del acumulado de Pareto en C08 y V13.
- La reconstrucción idempotente da los mismos recuentos en los 30 objetos, y las 15 exportaciones son idénticas byte a byte.
- Los SHA-256 de los 9 CSV procesados coinciden con la línea base, según V14 y según `sha256sum`.

---

## 13. Ampliación de la exportación de `fact_orders` (Fase 6, decisión D1)

**Motivo.** El dashboard de Power BI necesita, a nivel de pedido, varios atributos que ya existían y estaban validados en `vw_order_summary` (V04, V11, V12 y V16), pero que no se exportaban:
- vendedor único;
- ámbito del envío;
- distancia;
- momento de la valoración;
- método de pago principal.

Sin ellos, el análisis por tramos de distancia y las métricas de un solo vendedor solo podían salir de los marts, que no responden a los filtros.

**Cambio.**

| Archivo | Cambio |
|---|---|
| `sql/03_marts/12_vw_fact_orders_export.sql` (nuevo) | Vista `vw_fact_orders_export`. Selecciona de `vw_order_summary`, sin JOIN adicionales, las 34 columnas de `fact_orders` (mismo orden, sin transformar) y 10 atributos validados: `items_count`, `sellers_count`, `is_single_seller`, `shipping_scope`, `distance_km`, `distance_band`, `distance_band_order`, `review_timing`, `promise_status_at_answer` y `main_payment_type` |
| `sql/00_setup/01_drop_objects.sql` | `DROP VIEW IF EXISTS vw_fact_orders_export` |
| `src/sql_database.py` | `EXPORT_VIEW_FILES` en la construcción; las exportaciones pueden leer de una fuente distinta al nombre del archivo (`fact_orders` ← `vw_fact_orders_export`) |
| `notebooks/05_sql_analysis.ipynb` | Crea la vista antes de exportar; C18 compara con las columnas de la fuente; nueva validación C21 |
| `sql/README.md` y este informe | Documentación |

**Qué no cambia:**
- No se recalcula ninguna variable en Python, Power Query ni DAX.
- Las tablas del core, las vistas existentes y las definiciones de las fases 2-5 no cambian.
- `fact_orders.csv` mantiene su nombre, su clave y sus 99.441 filas, así que las relaciones R1-R5 de Power BI no cambian.
- La exportación sigue sin importes (D2).
- `distance_band_order` se incluye como clave de orden del tramo: es la misma columna de `vw_order_summary` que usa V16.

**Validación** (C21 y comprobación independiente):

| Comprobación | Resultado |
|---|---|
| Filas antes y después | 99.441 (34 columnas) → 99.441 (44 columnas) |
| `order_id` | 99.441 únicos, 0 duplicados, el mismo conjunto antes y después |
| 34 columnas originales | Idénticas, fila a fila, a la tabla `fact_orders`. El CSV anterior, regenerado y con el mismo SHA-256 que el registrado antes del cambio, es igual a las primeras 34 columnas del nuevo |
| 10 atributos nuevos frente a `vw_order_summary` | 0 discrepancias en los 99.441 pedidos |
| Atributos frente a las referencias de Python de la Fase 4 | 0 discrepancias: artículos, vendedores, vendedor único y método principal en 99.441 pedidos; momento de la valoración y plazo al responder en 98.673; distancia, tramo y ámbito en los 95.203 pedidos entregados con un único vendedor (distancia con tolerancia de 1e-6 km) |
| Nulos | `review_timing` es nulo en todos los pedidos sin valoración; `is_single_seller` es nulo en los 775 pedidos sin artículos |
| KPI de control recalculados desde los CSV exportados | Sin cambios: 96.478 pedidos entregados; 13.221.498,11 / 15.419.773,75 BRL; G′ 6.533 / 96.386; G′ con un vendedor 6.520 / 95.132 (entre estados 4.961 / 60.954, mismo estado 1.559 / 34.178); 94.661 pedidos con distancia y 471 sin ella; tramos 518 / 11.602 y 673 / 5.573; mediana en E de 10 días; 98.673 valoraciones con nota media de 4,09; grupos de V12 89.263 (4,29), 1.907 (3,72) y 4.430 (1,63) |
| Archivos que no debían cambiar | Mismo SHA-256: los 9 CSV procesados, las otras 14 exportaciones, los notebooks 01-04, los módulos anteriores de `src/` y los archivos SQL existentes salvo `01_drop_objects.sql` |

**Ejecución del notebook 05 tras D1:**
- **Primer intento:** falló por tiempo. La celda C20 (reconstrucción y reproducibilidad) superó el límite de 2 horas: se quedó parada cargando staging, una operación que normalmente tarda 15-30 s, por falta de memoria en el equipo (sección 12.6). Todas las celdas anteriores, incluida C21, terminaron sin error. La base de datos quedó a medio reconstruir y se volvió a generar.
- **Segundo intento**, desde un estado limpio:
  - el notebook se ejecuta completo, sin errores, en 20 minutos, con sus 56 celdas de código;
  - se superan las 18 validaciones V01-V18 y las 21 conciliaciones C01-C21, en total 599 comprobaciones (C21 aporta 80);
  - la reconstrucción idempotente da los mismos recuentos en los 31 objetos, y las 15 exportaciones son idénticas byte a byte.
