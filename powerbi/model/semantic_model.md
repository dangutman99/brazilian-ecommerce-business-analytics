# Modelo semántico del dashboard

Describe el modelo tal como lo genera `powerbi/tools/build_pbip.py` en `olist_dashboard.SemanticModel/definition/` (formato TMDL). No hay pasos manuales: tablas, consultas, tipos, relaciones, medidas y propiedades salen de las fuentes de `powerbi/`. `tools/open_dashboard.ps1` lo verifica con datos reales.

## 1. Inventario de tablas (17)

El modelo tiene **17 tablas**:
- **15 cargan un CSV** de las exportaciones validadas de la Fase 5 (`data/analytics/exports/`);
- **2 son auxiliares** y no leen ningún archivo.

| # | Tabla | Origen | Filas | Tipo | Visible | Función |
|---:|---|---|---:|---|---|---|
| 1 | `dim_date` | `dim_date.csv` | 800 | Dimensión, tabla de fechas | Sí | Un día natural del 04-09-2016 al 12-11-2018. Filtra por fecha de compra (R1). Añade `analysis_period` para el segmentador del periodo de tendencias (D2) |
| 2 | `dim_customer_person` | `dim_customer_person.csv` | 96.096 | Dimensión | Sí | Una persona por `customer_unique_id`, con cohorte e indicadores de recurrencia (D3). Filtra pedidos (R2) |
| 3 | `dim_seller` | `dim_seller.csv` | 3.095 | Dimensión | Sí | Vendedores y su estado. Filtra artículos (R7) |
| 4 | `dim_product` | `dim_product.csv` | 32.951 | Dimensión | Sí | Productos y `category_label`. Filtra artículos (R6) |
| 5 | `fact_orders` | `fact_orders.csv` | 99.441 | Hecho (cabecera) | Sí | Un pedido por fila: 34 columnas de `fact_orders` y 10 atributos validados (D1), más `status_group` e `items_group`. Contiene poblaciones logísticas (A, G′, G, E), puntualidad, ámbito, distancia y momento de la valoración. Incluye la columna calculada de presentación `promise_status_label` (apartado 4) |
| 6 | `fact_order_items` | `fact_order_items.csv` | 112.650 | Hecho | Sí | Artículos. Única fuente de los ingresos (D2: `price` y `freight_value` de pedidos entregados) |
| 7 | `fact_payments` | `fact_payments.csv` | 103.886 | Hecho | Sí | Registros de pago, con métodos y cuotas (`installments_group`). `payment_value` nunca se usa como venta |
| 8 | `fact_reviews` | `fact_reviews.csv` | 99.224 | Hecho | Sí | Valoraciones. Las medidas usan solo la más reciente de cada pedido (`is_latest_review = 1`) |
| 9 | `mart_cohort_retention` | `mart_cohort_retention.csv` | 278 | Mart desconectado | Sí | Matriz de retención por cohorte (periodo completo) |
| 10 | `mart_route_logistics` | `mart_route_logistics.csv` | 408 | Mart desconectado | Sí | Rutas estado del vendedor → estado del cliente (periodo completo) |
| 11 | `mart_logistics_populations` | `mart_logistics_populations.csv` | 4 | Mart desconectado | Sí | Conciliación de las poblaciones A, G′, G y E (periodo completo) |
| 12 | `mart_seller_performance` | `mart_seller_performance.csv` | 2.970 | Mart desconectado | Sí | Curva de Pareto de vendedores. También es la referencia de VAL-05 |
| 13 | `mart_monthly_kpis` | `mart_monthly_kpis.csv` | 20 | Mart de validación | **Oculta** | Referencia de VAL-03 (KPI mensuales) |
| 14 | `mart_category_performance` | `mart_category_performance.csv` | 74 | Mart de validación | **Oculta** | Referencia de VAL-04 (categorías) |
| 15 | `mart_satisfaction_by_delivery` | `mart_satisfaction_by_delivery.csv` | 12 | Mart de validación | **Oculta** | Referencia de VAL-08 (satisfacción) |
| 16 | `order_value_bands` | Tabla estática en Power Query (`#table`) | 6 | Auxiliar desconectada | Sí | Tramos de Gross Sales Value por pedido de q1_5 (0-50 … >1,000). Eje de las medidas `… in Value Band` |
| 17 | `_Measures` | Tabla calculada (`ROW("Value", BLANK())`) | 1 | Tabla de medidas | Sí (columna oculta) | Contenedor de las 137 medidas: 106 KPI en 7 carpetas y 31 de presentación |

Los marts y `order_value_bands` no tienen relaciones. Por eso los visuales que usan marts no responden a los segmentadores; la especificación los titula "(Full period)".

## 2. Power Query

- **Parámetro `ExportsFolder`:** de tipo texto y obligatorio.
  - El valor versionado es un marcador. `open_dashboard.ps1` escribe la ruta real (`<repositorio>/data/analytics/exports`) solo en la sesión de Power BI Desktop, así que los archivos del proyecto no cambian.
  - Power Query no admite rutas relativas.
- **Las 15 consultas de CSV**, una por tabla, son los scripts de `power_query/` sin modificar. Cada una:
  - comprueba que las columnas del CSV coinciden exactamente con la exportación validada; si no, falla con el error `Schema`;
  - convierte los campos vacíos en `null`, nunca en 0;
  - asigna tipos explícitos con la configuración regional `en-US`.
- **Grupos de consultas:** Parameters, Dimensions, Facts, Marts (full period), Validation marts y Auxiliary.

Correspondencia de tipos:

| Power Query | Modelo | Formato de columna |
|---|---|---|
| `type text` (identificadores, códigos postales, estados, etiquetas) | Texto | — |
| `type date` | Fecha | `yyyy-mm-dd` |
| `type datetime` | Fecha y hora | `yyyy-mm-dd hh:nn:ss` |
| `Int64.Type` (indicadores 0/1, recuentos, días) | Entero | `0` |
| `Currency.Type` (`price`, `freight_value`, `payment_value`) | Decimal fijo (sumas exactas al céntimo) | `"R$ "#,0.00` |
| `type number` (coordenadas, distancias, tasas de los marts) | Decimal | — |

## 3. Relaciones R1-R7

Las siete son activas, de varios a uno y con filtro en una sola dirección (de la tabla del lado 1 a la del lado *). No hay relaciones automáticas.

| # | Desde (lado *) | Hacia (lado 1) |
|---|---|---|
| R1 | `fact_orders[purchase_date_key]` | `dim_date[date_key]` |
| R2 | `fact_orders[customer_unique_id]` | `dim_customer_person[customer_unique_id]` |
| R3 | `fact_order_items[order_id]` | `fact_orders[order_id]` |
| R4 | `fact_payments[order_id]` | `fact_orders[order_id]` |
| R5 | `fact_reviews[order_id]` | `fact_orders[order_id]` |
| R6 | `fact_order_items[product_id]` | `dim_product[product_id]` |
| R7 | `fact_order_items[seller_id]` | `dim_seller[seller_id]` |

`dim_seller` y `dim_product` filtran artículos, no pedidos. Las medidas de vendedor llegan a `fact_orders` y `fact_reviews` con `TREATAS` sobre los `order_id` de los artículos del contexto.

## 4. Propiedades del modelo

| Propiedad | Valor | Efecto |
|---|---|---|
| `culture` / `sourceQueryCulture` | `en-US` | Configuración regional de importación y del modelo |
| Anotación `__PBI_TimeIntelligenceEnabled` | `0` | *Fecha y hora automáticas* desactivado: no se crean tablas de fechas ocultas |
| Relaciones automáticas | Ninguna | El modelo define exactamente R1-R7; la validación falla si hay más |
| `dim_date` | `dataCategory: Time` y `date_key` como clave | Tabla de fechas marcada (lo necesitan `DATEADD` y `SAMEPERIODLASTYEAR`) |
| `discourageImplicitMeasures` | Activado | Los visuales usan medidas explícitas, no sumas automáticas de columnas |
| `summarizeBy` | `none` en todas las columnas | Un arrastre accidental no suma atributos |
| Ordenar por columna | `day_name` por `day_of_week`, `distance_band` por `distance_band_order`, `order_value_band` por `band_order` | Orden lógico en ejes y segmentadores |
| Columna calculada `fact_orders[promise_status_label]` | `COALESCE(fact_orders[promise_status_at_answer], "Not applicable")` | Etiqueta del segundo nivel de la matriz de satisfacción. La columna de origen y sus nulos no cambian (revisión de presentación del 12-12-2026, autorizada) |

**Columnas ocultas en la vista de informe.** Siguen disponibles para las medidas y para los visuales definidos en el proyecto:
- claves de los hechos;
- coordenadas;
- indicadores técnicos de `fact_orders` (`rule_*`, `in_population_*`, `has_*_inconsistency`, `has_inconsistent_dates`, `is_long_delivery`, `is_logistically_valid` e `is_late_delivery`);
- importes sumables (`price`, `freight_value` y `payment_value`);
- `review_score`.

## 5. Medidas

Hay 106 medidas KPI en `_Measures` (las 102 aprobadas en la entrega 1, sin cambios, y 4 aprobadas en la revisión de la entrega 2) y 31 medidas de texto de presentación (carpeta "99 Display Labels"), todas con formato y carpeta de visualización: 5 para subtítulos y notas, `Label Purchase Period` y 25 `Tooltip <medida>`. Estas 26 últimas se añadieron en la revisión de presentación del 12-12-2026. El inventario completo, con definición DAX, formato y población, está en [`dax/measure_catalog.md`](../dax/measure_catalog.md).

| Carpeta | Medidas |
|---|---:|
| 01 Commercial | 16 |
| 02 Trends & Growth | 12 |
| 03 Customers | 17 |
| 04 Products & Sellers | 24 (20 + 4 de la entrega 2) |
| 05 Logistics | 21 |
| 06 Payments | 10 |
| 07 Satisfaction | 6 |
