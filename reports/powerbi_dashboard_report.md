# Dashboard de Power BI: construcción y validación (Fase 6, entrega 2)

| Elemento | Valor |
|---|---|
| Proyecto | `powerbi/olist_dashboard.pbip` (modelo TMDL + informe PBIR) |
| Páginas | 6, en un lienzo de 1280 × 720 con el tema `olist_portfolio_theme.json` |
| Visuales | 107: 40 tarjetas KPI (35 de las filas de KPI y 5 del panel interanual), 19 segmentadores, 28 gráficos y tablas, 20 cuadros de texto (títulos, subtítulos de periodo, notas) |
| Medidas | 106 medidas KPI: las 102 validadas en la entrega 1, sin cambios, y 4 aprobadas en la revisión de la entrega 2 (apartado 5). Además, 31 medidas de texto de presentación: 5 de subtítulos y notas, y 26 añadidas en la revisión de presentación del 12-12-2026 (apartado 6.3) |
| Validación | 11 validaciones VAL y 3 comprobaciones de interacción INT superadas. Última ejecución completa en una sesión nueva de Power BI Desktop 2.160.1233.0, tras la revisión de presentación (2026-12-12 18:03 – 18:10). Antes: 2.160.1151.0, el 2026-12-03 |
| Capturas | `reports/figures/powerbi/01_…06_*.png`. La 04 se recapturó el 2026-12-12 (Pareto con textos nuevos). Las demás se conservan: su aspecto por defecto no cambia (diferencia de 0 a 29 píxeles de suavizado frente a una nueva captura) |

Todo el dashboard se genera por código a partir de las fuentes de `powerbi/`. Con un solo comando (`powerbi/open_dashboard.cmd`) se abre, se actualiza, se valida y, opcionalmente, se capturan las páginas. Ver [`powerbi/README.md`](../powerbi/README.md).

Las capturas reflejan el estado por defecto: segmentador *Analysis Period* = "Trend window (Jan 2017 – Aug 2018)", sin otros filtros.

**Formato regional.** El informe fija su propia configuración regional, inglés (Estados Unidos), mediante `settings.locale = "en-US"` de `report.json` (esquema PBIR 3.3.0). Microsoft la define como "Report specific locale that takes precedence over browser and os locale". Por eso los números se muestran en formato inglés en cualquier equipo ("R$ 15,373,120.01", "96,211", "93.21%").
- La cultura del modelo (`en-US`) y las cadenas de formato de las medidas no cambian.
- Tampoco cambia ninguna preferencia de Power BI Desktop.
- Lo único que sigue el idioma de la interfaz de Desktop es el texto "Todas" (*All*) de los segmentadores desplegables. Por eso los importes y los ejes se muestran sin unidades abreviadas: los sufijos "mill." / "M" también dependen de ese idioma.
- **Excepción corregida el 12-12-2026:** las tarjetas KPI (`cardVisual`) formateaban los campos de su tooltip con el idioma de Desktop: "89.853", "18,03%". Ahora esos campos son medidas de texto `Tooltip <medida>` con `FORMAT(..., "en-US")` (apartado 6.3).

## 1. Diseño común

| Elemento | Decisión |
|---|---|
| Cabecera | Título de página, subtítulo dinámico "Purchase date: …" (`[Label Purchase Period]`: un solo mes, "Nov 2017", o un intervalo, "Jan 2017 – Aug 2018") y tres segmentadores sincronizados: Analysis Period, Year-Month y Customer State |
| Fila de KPI | 6 tarjetas (`cardVisual`) de 200 × 96: título, contexto breve y valor. Valores completos, sin abreviar; los importes de millones usan una fuente algo menor |
| Área principal | Entre 4 y 6 visuales por página, con título descriptivo y unidades (R$, %, días), y subtítulo metodológico cuando hace falta |
| Nota al pie | Población y denominadores de la página, en 8 pt |
| Color | Azul marino para volúmenes e importes; verde para resultados favorables (puntualidad, crecimiento, notas altas); rojo para desfavorables (retraso, 1 estrella); gris para intervalos de confianza y muestras pequeñas; ámbar para la serie secundaria (media móvil, cuota acumulada) |
| Formatos | `"R$ "#,0.00` en importes; tasas con 2 decimales en KPI y tablas y con 1 decimal en etiquetas de gráficos; intervalos como "95% CI [low; high]"; meses como `yyyy-mm` |
| Accesibilidad | Texto alternativo en los 88 visuales de datos y segmentadores (los 19 cuadros de texto sin datos no lo necesitan). El color nunca es el único código: series con leyenda, CI con línea discontinua y muestras pequeñas explicadas en el subtítulo |

## 2. Páginas

### 2.1 Executive Overview

![Executive Overview](figures/powerbi/01_executive_overview.png)

- KPI de negocio del periodo, con la puntualidad acompañada de su intervalo de Wilson en el subtítulo.
- Tendencia mensual del GSV con media móvil de 3 meses.
- Panel interanual enero-agosto, que ignora los segmentadores de fecha.
- Resultado de los pedidos, composición de ingresos y puntualidad mensual.

### 2.2 Sales & Orders

![Sales & Orders](figures/powerbi/02_sales_orders.png)

- Pedidos (todos los estados) y pedidos entregados por mes, con el crecimiento mensual del GSV en el eje secundario.
- Pedidos por estado.
- Distribución por tramo de importe (`order_value_bands`) y por número de artículos.
- AOV mensual total y de producto.

### 2.3 Customer Analytics

![Customer Analytics](figures/powerbi/03_customer_analytics.png)

- KPI del periodo seleccionado frente a KPI históricos, etiquetados como "Historical (all periods)".
- Clientes nuevos frente a recurrentes por mes.
- Curva y matriz de retención por cohorte (periodo completo).
- Top 10 de estados por clientes.

### 2.4 Product & Seller Performance

![Product & Seller Performance](figures/powerbi/04_product_seller.png)

- **Segmentador Category:** propio de la página; filtra solo artículos y métricas de vendedor.
- **Pareto de las 20 primeras categorías:** la cuota acumulada se calcula sobre las 74 categorías; en la categoría 20 vale 84,06 %.
- **Curva de concentración de vendedores** (mart, periodo completo).
- **Dispersión de puntualidad frente a satisfacción** de los vendedores que cumplen ambos umbrales.
- **Top 15 de vendedores por tasa de retraso**, entre los que tienen 50 o más pedidos de un único vendedor en G′:
  - incluye el intervalo de Wilson y barras de datos;
  - incluye su puesto histórico por ingresos entre los 2.970 vendedores.

### 2.5 Geography & Logistics

![Geography & Logistics](figures/powerbi/05_geography_logistics.png)

- **KPI de puntualidad (G′) y duraciones (E):** los intervalos de la Delay Rate y de la puntualidad se muestran por separado.
- **Retraso mensual con su IC al 95 %.**
- **Retraso por estado:** en gris los estados con menos de 150 entregas.
- **Mismo estado frente a otro estado.**
- **Sensibilidad a la población:** A, G′, G y E.
- **Retraso por tramo de distancia:** con el recuento de pedidos sin distancia debajo.
- **Top 10 de rutas por volumen** (periodo completo).

### 2.6 Payments & Customer Satisfaction

![Payments & Customer Satisfaction](figures/powerbi/06_payments_satisfaction.png)

- **Pagos:** valor pagado (rotulado "Payments, not sales"), métodos de pago y cuotas.
- **Valoraciones:** distribución de notas de la última valoración.
- **Matriz de satisfacción:** por resultado de la entrega y momento de la valoración, con escala rojo-verde.
- **Nota media frente a Delay Rate por mes:** con la nota "Temporal association, not causation".

## 3. Inventario de visuales

Generado a partir de los archivos PBIR. Las medidas aparecen entre corchetes y las columnas como `tabla[columna]`. El símbolo ⊘ marca los visuales de periodo completo, que no reciben interacciones de los demás visuales de la página. Los cuadros de texto (títulos, notas y subtítulo de periodo) se omiten.

**Tooltips de las tarjetas KPI.** Cada medida `[X]` que aparece en un tooltip de tarjeta se muestra mediante su medida de texto `[Tooltip X]`, con la etiqueta "X". Esto se hace en 19 tarjetas con 25 medidas distintas. El valor es el mismo, formateado en en-US (apartado 6.3).

### 1. Executive Overview

| Visual | Tipo | Campos (por rol) | Filtros de visual |
|---|---|---|---|
| Slicer: Analysis Period | Slicer | **Values**: dim_date[analysis_period] | sync group `sync_analysis_period` |
| Slicer: Year-Month | Slicer | **Values**: dim_date[year_month] | sync group `sync_year_month` |
| Slicer: Customer State | Slicer | **Values**: fact_orders[customer_state] | sync group `sync_customer_state` |
| Gross Sales Value | KPI card | **Data**: [Gross Sales Value]<br>**Tooltips**: [Product Revenue], [Freight Revenue] | — |
| Delivered Orders | KPI card | **Data**: [Delivered Orders]<br>**Tooltips**: [Total Orders], [Delivered Orders Share] | — |
| Average Order Value | KPI card | **Data**: [Total AOV]<br>**Tooltips**: [Product AOV] | — |
| Unique Customers | KPI card | **Data**: [Unique Customers] | — |
| On-Time Delivery Rate | KPI card | **Data**: [On-Time Delivery Rate]<br>**Tooltips**: [On-Time Deliveries (G')], [Deliveries (G')] | — |
| Avg Review Score | KPI card | **Data**: [Avg Review Score]<br>**Tooltips**: [Reviews (Latest)] | — |
| Monthly Gross Sales Value (R$) | Column + line combo | **Category**: dim_date[year_month]<br>**Y**: [Gross Sales Value]<br>**Y2**: [GSV 3M Moving Average]<br>**Tooltips**: [Delivered Orders], [Total AOV], [GSV MoM Growth] | dim_date[is_in_trend_period] = 1 |
| GSV Jan–Aug 2017 | KPI card | **Data**: [GSV Jan-Aug 2017] | — |
| GSV Jan–Aug 2018 | KPI card | **Data**: [GSV Jan-Aug 2018] | — |
| GSV growth (2018 vs 2017) | KPI card | **Data**: [GSV YoY Growth Jan-Aug] | — |
| Orders growth (all statuses) | KPI card | **Data**: [Orders YoY Growth Jan-Aug] | — |
| Delivered orders growth | KPI card | **Data**: [Delivered Orders YoY Growth Jan-Aug] | — |
| Order Outcome (all statuses) | Donut | **Category**: fact_orders[status_group]<br>**Y**: [Total Orders]<br>**Tooltips**: [Orders Share by Status Group] | — |
| Revenue Composition (delivered orders) | 100% stacked bar | **Y**: [Product Revenue], [Freight Revenue]<br>**Tooltips**: [Freight Share of GSV] | — |
| Monthly On-Time Delivery Rate (population G′) | Line chart | **Category**: dim_date[year_month]<br>**Y**: [On-Time Delivery Rate]<br>**Tooltips**: [On-Time Deliveries (G')], [Deliveries (G')] | dim_date[is_in_trend_period] = 1 |

### 2. Sales & Orders

| Visual | Tipo | Campos (por rol) | Filtros de visual |
|---|---|---|---|
| Slicer: Analysis Period | Slicer | **Values**: dim_date[analysis_period] | sync group `sync_analysis_period` |
| Slicer: Year-Month | Slicer | **Values**: dim_date[year_month] | sync group `sync_year_month` |
| Slicer: Customer State | Slicer | **Values**: fact_orders[customer_state] | sync group `sync_customer_state` |
| Total Orders | KPI card | **Data**: [Total Orders] | — |
| Delivered Share | KPI card | **Data**: [Delivered Orders Share]<br>**Tooltips**: [Delivered Orders], [Total Orders] | — |
| Product Revenue | KPI card | **Data**: [Product Revenue] | — |
| Freight Revenue | KPI card | **Data**: [Freight Revenue] | — |
| Product AOV | KPI card | **Data**: [Product AOV]<br>**Tooltips**: [Delivered Orders] | — |
| Items Sold | KPI card | **Data**: [Items Sold] | — |
| Monthly Orders and GSV Growth (MoM %) | Column + line combo | **Category**: dim_date[year_month]<br>**Y**: [Total Orders], [Delivered Orders]<br>**Y2**: [GSV MoM Growth]<br>**Tooltips**: [Canceled or Unavailable Orders], [GSV Previous Month] | dim_date[is_in_trend_period] = 1 |
| Orders by Status (all statuses) | Bar chart | **Category**: fact_orders[order_status]<br>**Y**: [Total Orders]<br>**Tooltips**: [Orders Share by Status Group] | — |
| Order Value Distribution (R$ per order) | Column chart | **Category**: order_value_bands[order_value_band]<br>**Y**: [Delivered Orders in Value Band]<br>**Tooltips**: [GSV in Value Band] | — |
| Items per Order (delivered orders) | Column chart | **Category**: fact_orders[items_group]<br>**Y**: [Delivered Orders]<br>**Tooltips**: [Gross Sales Value], [Total AOV] | fact_orders[items_group] not blank |
| Monthly Average Order Value (R$) | Line chart | **Category**: dim_date[year_month]<br>**Y**: [Total AOV], [Product AOV]<br>**Tooltips**: [Delivered Orders] | dim_date[is_in_trend_period] = 1 |

### 3. Customer Analytics

| Visual | Tipo | Campos (por rol) | Filtros de visual |
|---|---|---|---|
| Slicer: Analysis Period | Slicer | **Values**: dim_date[analysis_period] | sync group `sync_analysis_period` |
| Slicer: Year-Month | Slicer | **Values**: dim_date[year_month] | sync group `sync_year_month` |
| Slicer: Customer State | Slicer | **Values**: fact_orders[customer_state] | sync group `sync_customer_state` |
| Unique Customers | KPI card | **Data**: [Unique Customers] | — |
| New Customers | KPI card | **Data**: [New Customers]<br>**Tooltips**: [Active Customers (Monthly Sum)] | — |
| Repeat Customer Rate | KPI card | **Data**: [Repeat Customer Rate (Selected Period)]<br>**Tooltips**: [Repeat Customers (Selected Period)], [Unique Customers] | — |
| Historical Repeat Rate | KPI card | **Data**: [Historical Repeat Customer Rate]<br>**Tooltips**: [Historical Repeat Customers], [Historical Customers with Delivered Orders] | — |
| Same-Day Repeats | KPI card | **Data**: [Historical Same-Day Repeat Share]<br>**Tooltips**: [Historical Same-Day Repeat Customers], [Historical Other-Day Repeat Customers] | — |
| GSV per Customer | KPI card | **Data**: [GSV per Customer] | — |
| New vs Returning Customers (monthly) | Stacked column + line combo | **Category**: dim_date[year_month]<br>**Y**: [New Customers], [Returning Customers]<br>**Y2**: [Returning Customers Share]<br>**Tooltips**: [Active Customers (Monthly Sum)] | dim_date[is_in_trend_period] = 1 |
| Retention Curve (Full period) ⊘ | Line chart | **Category**: mart_cohort_retention[months_since_first_purchase]<br>**Y**: [Cohort Retention]<br>**Tooltips**: [Cohort Customers] | mart_cohort_retention[is_cohort_in_trend_period] = 1; mart_cohort_retention[months_since_first_purchase] between 1 and 12 |
| Cohort Retention Matrix (Full period) ⊘ | Matrix | **Rows**: mart_cohort_retention[cohort_month]<br>**Columns**: mart_cohort_retention[months_since_first_purchase]<br>**Values**: [Cohort Retention] | mart_cohort_retention[is_cohort_in_trend_period] = 1; mart_cohort_retention[months_since_first_purchase] between 1 and 12 |
| Customers by State (top 10, by order location) | Bar chart | **Category**: fact_orders[customer_state]<br>**Y**: [Unique Customers]<br>**Tooltips**: [Gross Sales Value] | Top 10 fact_orders[customer_state] by Unique Customers |

### 4. Product & Seller Performance

| Visual | Tipo | Campos (por rol) | Filtros de visual |
|---|---|---|---|
| Slicer: Analysis Period | Slicer | **Values**: dim_date[analysis_period] | sync group `sync_analysis_period` |
| Slicer: Year-Month | Slicer | **Values**: dim_date[year_month] | sync group `sync_year_month` |
| Slicer: Customer State | Slicer | **Values**: fact_orders[customer_state] | sync group `sync_customer_state` |
| Product Revenue | KPI card | **Data**: [Product Revenue] | — |
| Items Sold | KPI card | **Data**: [Items Sold] | — |
| Avg Item Price | KPI card | **Data**: [Avg Item Price] | — |
| Sellers with Sales | KPI card | **Data**: [Sellers with Sales] | — |
| Top 10% Sellers Share | KPI card | **Data**: [Top 10% Sellers Revenue Share]<br>**Tooltips**: [Sellers to Reach 80% Revenue Share], [Top 20% Sellers Revenue Share] | — |
| Slicer: Category | Slicer | **Values**: dim_product[category_label] | — |
| Category Revenue Pareto (top 20 categories) | Column + line combo | **Category**: dim_product[category_label]<br>**Y**: [Product Revenue]<br>**Y2**: [Category Cumulative Revenue Share (All Categories)], rotulada "Cumulative revenue share (current filters)"<br>**Tooltips**: [Category Revenue Rank], [Items Sold], [Items Sold Share (All Categories)], rotulada "Share of items sold (current filters)", [Delivered Orders (Item Context)] | Top 20 dim_product[category_label] by Product Revenue |
| Seller Revenue Concentration (Full period) ⊘ | Line chart | **Category**: mart_seller_performance[revenue_rank]<br>**Y**: Max(mart_seller_performance[cumulative_revenue_share_pct]) | — |
| Seller Punctuality vs Satisfaction | Scatter | **Category**: dim_seller[seller_id]<br>**Y**: [Seller Avg Review Score]<br>**X**: [Seller Delay Rate]<br>**Size**: [Product Revenue]<br>**Tooltips**: [Seller Deliveries (G', Single Seller)], [Seller Delay Rate CI Low], [Seller Delay Rate CI High], [Seller Reviews (Single Seller)] | [Seller Meets Punctuality Threshold] = 1; [Seller Meets Satisfaction Threshold] = 1 |
| Top 15 Sellers by Delay Rate (50+ single-seller G′ orders) | Table | **Values**: dim_seller[seller_id], dim_seller[seller_state], [Historical Seller Revenue Rank], [Seller Deliveries (G', Single Seller)], [Seller Delay Rate], [Seller Delay Rate CI Low], [Seller Delay Rate CI High], [Seller Median Delivery Days (E)], [Seller Avg Review Score], [Seller Reviews (Single Seller)], [Product Revenue] | [Seller Meets Punctuality Threshold] = 1; Top 15 dim_seller[seller_id] by Seller Delay Rate (Eligible Sellers) |

### 5. Geography & Logistics

| Visual | Tipo | Campos (por rol) | Filtros de visual |
|---|---|---|---|
| Slicer: Analysis Period | Slicer | **Values**: dim_date[analysis_period] | sync group `sync_analysis_period` |
| Slicer: Year-Month | Slicer | **Values**: dim_date[year_month] | sync group `sync_year_month` |
| Slicer: Customer State | Slicer | **Values**: fact_orders[customer_state] | sync group `sync_customer_state` |
| Delay Rate | KPI card | **Data**: [Delay Rate]<br>**Tooltips**: [Late Deliveries (G')], [Deliveries (G')] | — |
| On-Time Delivery Rate | KPI card | **Data**: [On-Time Delivery Rate]<br>**Tooltips**: [On-Time Deliveries (G')], [Deliveries (G')] | — |
| Median Delivery Time | KPI card | **Data**: [Median Delivery Time (E)]<br>**Tooltips**: [Orders (E)] | — |
| Avg Delivery Time | KPI card | **Data**: [Avg Delivery Time (E)] | — |
| Median Promised Time | KPI card | **Data**: [Median Estimated Delivery Time (E)] | — |
| Deliveries (G′) | KPI card | **Data**: [Deliveries (G')]<br>**Tooltips**: [Late Deliveries (G')], [Delay Rate (G Sensitivity)] | — |
| Monthly Delay Rate with 95% CI (population G′) | Line chart | **Category**: dim_date[year_month]<br>**Y**: [Delay Rate], [Delay Rate CI Low], [Delay Rate CI High]<br>**Tooltips**: [Late Deliveries (G')], [Deliveries (G')], [Median Delivery Time (E)] | dim_date[is_in_trend_period] = 1 |
| Delay Rate by Customer State (population G′) | Bar chart | **Category**: fact_orders[customer_state]<br>**Y**: [Delay Rate]<br>**Tooltips**: [Deliveries (G')], [Late Deliveries (G')], [Median Delivery Time (E)] | — |
| Same-State vs Inter-State (single-seller orders) | Table | **Values**: fact_orders[shipping_scope], [Delivered Orders (Single Seller)], [Avg Order Freight (Single Seller)], [Deliveries (G', Single Seller)], [Delay Rate (Single Seller)], [Median Delivery Time (E)] | fact_orders[shipping_scope] not blank |
| Delay Rate by Distance Band (single-seller) | Column + line combo | **Category**: fact_orders[distance_band]<br>**Y**: [Delay Rate (Single Seller)]<br>**Y2**: [Median Delivery Time (E)]<br>**Tooltips**: [Deliveries (G', Single Seller)], [Late Deliveries (G', Single Seller)] | fact_orders[distance_band] not blank |
| Top Routes by Volume (Full period) ⊘ | Table | **Values**: mart_route_logistics[seller_state], mart_route_logistics[customer_state], mart_route_logistics[delivered_orders], mart_route_logistics[mean_order_freight], mart_route_logistics[late_rate_pct_g_prime], mart_route_logistics[median_delivery_days_e] | Top 10 mart_route_logistics[route_label] by Sum(delivered_orders) |
| Population Sensitivity (Full period · not affected by slicers) ⊘ | Table | **Values**: mart_logistics_populations[population_order], mart_logistics_populations[population], mart_logistics_populations[population_use], mart_logistics_populations[late_orders], mart_logistics_populations[delivered_orders], mart_logistics_populations[late_rate_pct], mart_logistics_populations[ci95_low_pct], mart_logistics_populations[ci95_high_pct] | — |

### 6. Payments & Customer Satisfaction

| Visual | Tipo | Campos (por rol) | Filtros de visual |
|---|---|---|---|
| Slicer: Analysis Period | Slicer | **Values**: dim_date[analysis_period] | sync group `sync_analysis_period` |
| Slicer: Year-Month | Slicer | **Values**: dim_date[year_month] | sync group `sync_year_month` |
| Slicer: Customer State | Slicer | **Values**: fact_orders[customer_state] | sync group `sync_customer_state` |
| Payment Value | KPI card | **Data**: [Payment Value] | — |
| Installment Rate | KPI card | **Data**: [Installment Rate]<br>**Tooltips**: [Installment Payments], [Card Payments (Valid Installments)] | — |
| Avg Installments | KPI card | **Data**: [Avg Installments] | — |
| Reviews | KPI card | **Data**: [Reviews (Latest)] | — |
| Avg Review Score | KPI card | **Data**: [Avg Review Score]<br>**Tooltips**: [Median Review Score] | — |
| 1-Star Reviews | KPI card | **Data**: [1-Star Review Share]<br>**Tooltips**: [5-Star Review Share] | — |
| Payment Methods | Bar chart | **Category**: fact_payments[payment_type]<br>**Y**: [Payment Value Share], [Orders Using Method Share]<br>**Tooltips**: [Payment Records], [Payment Value], [Orders with Payments] | — |
| Credit Card Installments | Column chart | **Category**: fact_payments[installments_group]<br>**Y**: [Card Payments Share]<br>**Tooltips**: [Card Payments (Valid Installments)] | — |
| Review Score Distribution | Column chart | **Category**: fact_reviews[review_score]<br>**Y**: [Review Share]<br>**Tooltips**: [Reviews (Latest)] | — |
| Satisfaction by Delivery Outcome and Review Timing | Matrix | **Rows**: fact_orders[delivery_outcome], fact_orders[promise_status_label] (columna de presentación sobre `promise_status_at_answer`)<br>**Columns**: fact_orders[review_timing]<br>**Values**: [Avg Review Score], [Reviews (Latest)] | — |
| Monthly Review Score vs Delay Rate | Line chart | **Category**: dim_date[year_month]<br>**Y**: [Avg Review Score]<br>**Y2**: [Delay Rate]<br>**Tooltips**: [Reviews (Latest)], [Deliveries (G')] | dim_date[is_in_trend_period] = 1 |

## 4. Filtros, segmentadores e interacciones

| Elemento | Implementación |
|---|---|
| Analysis Period | `dim_date[analysis_period]`. Selección única, desmarcable; por defecto "Trend window (Jan 2017 – Aug 2018)". Sin selección se ve el histórico completo |
| Year-Month | `dim_date[year_month]`, selección múltiple |
| Customer State | `fact_orders[customer_state]`, selección múltiple con búsqueda |
| Sincronización | Los tres segmentadores de cabecera están en las seis páginas con el mismo grupo (`sync_analysis_period`, `sync_year_month`, `sync_customer_state`): una selección en una página se aplica en todas |
| Category (página 4) | `dim_product[category_label]`, con búsqueda y sin sincronizar. Por la relación R6 filtra artículos; por eso cambia ingresos, artículos, vendedores y métricas de vendedor, pero no pedidos, pagos ni puntualidad de cabecera (INT-01) |
| Tendencias | Todos los visuales con eje mensual llevan el filtro de visual `dim_date[is_in_trend_period] = 1`: nunca muestran 2016 ni septiembre-octubre de 2018, aunque el segmentador esté vacío (INT-01) |
| Periodo completo | Retención (curva y matriz), concentración de vendedores, rutas y sensibilidad a la población usan marts sin relaciones. Llevan "(Full period)" en el título y "Not affected by slicers" en el subtítulo, y tienen la interacción desde todos los demás visuales de su página en *Ninguna* (`NoFilter`) |
| KPI históricos | Las medidas `Historical …` y la comparación enero-agosto ignoran los segmentadores de fecha y lo dicen en su etiqueta (INT-03) |
| Relaciones | Sin relaciones nuevas: las 7 aprobadas, de filtro único. Vendedor y categoría no atribuyen pagos ni datos de cabecera de pedido (INT-01) |
| Filtrado cruzado | Se mantiene el comportamiento por defecto entre visuales de hechos. Los gráficos de columnas y combinados resaltan; los gráficos de líneas de Power BI no admiten resaltado y filtran |

## 5. Medidas utilizadas y restricciones analíticas

- **Sin cálculos de KPI en los visuales:** todos los valores salen de medidas del modelo. Las columnas se usan solo como ejes, categorías o filas.
- **Medidas aprobadas:** las 102 medidas de la entrega 1 conservan definición, carpeta y formato, comprobado comparando `measures.dax` con la versión aprobada.
- **Medidas nuevas de esta revisión** (en `dax/measures.dax`, carpeta "04 Products & Sellers"):

  | Medida | Definición | Responde a los filtros | Uso |
  |---|---|---|---|
  | `Category Cumulative Revenue Share (All Categories)` | Igual que `Category Cumulative Revenue Share` (Product Revenue de pedidos entregados, al céntimo, los empates comparten acumulado), pero numerador y denominador recorren todas las categorías: `REMOVEFILTERS(dim_product[category_label])` en lugar de `ALLSELECTED` | Sí a fecha y estado del cliente; no a los filtros de categoría (Top N del visual y segmentador Category) | Línea del Pareto Top 20 |
  | `Items Sold Share (All Categories)` | Items Sold de la categoría / Items Sold de todas las categorías | Igual que la anterior | Tooltip del Pareto |
  | `Seller Delay Rate (Eligible Sellers)` | `[Seller Delay Rate]` si el vendedor tiene 50+ pedidos de G′ con un único vendedor; en blanco si no. Mismo numerador, denominador y población | Sí | Criterio del Top 15 de la tabla de vendedores |
  | `Historical Seller Revenue Rank` | Puesto por Product Revenue redondeado al céntimo entre los vendedores con ventas entregadas (2.970): número de vendedores con más ingresos + 1. Los empates comparten puesto; no se desempata por `seller_id` | **No**: ignora todos los filtros (`REMOVEFILTERS()`). Es la posición histórica de periodo completo, y lo dicen su nombre ("Historical"), la columna "Revenue rank (all-time)" y el subtítulo del visual | Columna de la tabla de vendedores |
- **Única agregación de columna:** `Max(mart_seller_performance[cumulative_revenue_share_pct])`, en la curva de concentración. Cada rango tiene un único valor, que los empates comparten, así que el máximo es ese mismo valor del mart.
- **Tablas de rutas y de poblaciones:** muestran las columnas de sus marts tal como las calculó SQL.
- **Poblaciones:**
  - ingresos y AOV sobre pedidos entregados;
  - puntualidad sobre G′ y duraciones sobre E;
  - métricas de vendedor, ruta, ámbito y distancia solo con pedidos de un único vendedor;
  - última valoración por pedido;
  - umbral de 50 observaciones en la dispersión y en la lista de vendedores.

  Lo indica cada título, subtítulo o nota al pie.
- **Ventas frente a pagos:** la página 6 rotula el valor pagado como "Payments, not sales", y su nota al pie dice que nunca se usa como ingreso.
- **Medidas de presentación** (`dax/display_measures.dax`, carpeta "99 Display Labels"). Solo componen textos a partir de medidas validadas:

  | Medida | Uso |
  |---|---|
  | `[Label Purchase Date]` | Subtítulo de cabecera hasta el 12-12-2026. Se conserva sin cambios, pero ya no la usa ningún visual |
  | `[Label Purchase Period]` | Subtítulo de cabecera "Purchase date: …": un mes ("Nov 2017") o un intervalo ("Jan 2017 – Aug 2018"). Reutiliza `[Selected Period Label]` |
  | `[Tooltip X]` (25 medidas) | Campos de tooltip de las tarjetas KPI: `FORMAT([X], <formato de X>, "en-US")`, en blanco si `[X]` lo está |
  | `[Label On-Time Delivery Rate CI]` | "95% CI [low; high]" de la puntualidad (páginas 1 y 5) |
  | `[Label Delay Rate CI]` | "95% CI [low; high]" de la Delay Rate (página 5) |
  | `[Label Sellers to Reach 80%]` | "N sellers reach 80% of revenue" (página 4) |
  | `[Label Orders without Distance]` | Nota de pedidos sin distancia (página 5) |

- **Columnas de presentación:**
  - `mart_route_logistics[route_label]` ("SP → RJ"), añadida en Power Query, identifica cada ruta para el filtro Top 10.
  - `fact_orders[promise_status_label]`, columna calculada DAX `COALESCE(fact_orders[promise_status_at_answer], "Not applicable")`, autorizada el 12-12-2026. Es el segundo nivel de la matriz de satisfacción.

  Ninguna cambia valores. La columna original y sus nulos siguen intactos.
- **Medidas sin formato de origen en los marts:** las tasas aparecen en escala 0-100 con el rótulo "%".

## 6. Validación

Ejecutada por `powerbi/tools/open_dashboard.ps1` en una sesión nueva de Power BI Desktop. El resultado completo está en [`powerbi_validation_report.md`](powerbi_validation_report.md).

| Bloque | Resultado |
|---|---|
| Cargas | 17/17 tablas en estado *Ready*, con las filas esperadas |
| Relaciones | 7/7 activas, varios a uno y de filtro único |
| Medidas | 137/137 sin errores (106 KPI + 31 de presentación) |
| VAL-01 a VAL-11 | 11/11 superadas: los KPI coinciden con las fases 4 y 5 |
| INT-01 | Segmentadores y relaciones: periodo, mes y estado filtran lo que deben; categoría y vendedor no atribuyen pagos ni cabecera de pedido |
| INT-02 | Filtros de visual, emulando la consulta de cada visual. Pareto Top 20: 20 categorías, y su cuota acumulada coincide con el mart en las 20, con 84,06 % en la 20.ª. Top 10 de estados: no altera los valores. Top 15 de vendedores: 15 vendedores, todos con 50+ pedidos, y exactamente los 15 elegibles con mayor tasa. Ranking histórico: coincide con `revenue_rank` del mart en los 2.970 vendedores y no cambia con segmentadores |
| INT-03 | Marts y KPI históricos: no cambian con periodo, estado ni categoría |
| Capturas | Las 6 páginas cargan sin errores de visual |
| Integridad | Exportaciones idénticas a la Fase 5 (SHA-256); CSV procesados, base SQLite, notebooks, `src/` y `sql/` sin cambios |

### 6.1 Crecimiento interanual enero-agosto (Executive Overview)

Fórmula: crecimiento = (valor enero-agosto 2018 − valor enero-agosto 2017) / valor enero-agosto 2017. Los tres crecimientos se recalcularon de forma independiente:
- **Python:** pandas sobre los CSV procesados de la Fase 3, con ingresos = price + freight de pedidos entregados y fecha = día de compra.
- **SQL:** SQLite de la Fase 5.
- **Power BI:** medidas `GSV Jan-Aug 2017`, `GSV Jan-Aug 2018`, `GSV YoY Growth Jan-Aug`, `Orders YoY Growth Jan-Aug` y `Delivered Orders YoY Growth Jan-Aug`.

| Métrica | Ene-ago 2017 | Ene-ago 2018 | Cálculo | Crecimiento | Python | SQL | Power BI | Publicado (fases 4 y 5) |
|---|---:|---:|---|---:|---:|---:|---:|---:|
| Gross Sales Value | R$ 3,472,898.25 | R$ 8,451,584.77 | (8,451,584.77 − 3,472,898.25) / 3,472,898.25 | **143.36 %** | 1.4335826050 | 1.4335826050 | 1.4335826050 | +143,4 % |
| Pedidos (todos los estados) | 22,968 | 53,991 | (53,991 − 22,968) / 22,968 | **135.07 %** | 1.3507053292 | 1.3507053292 | 1.3507053292 | +135,1 % |
| Pedidos entregados | 21,998 | 52,783 | (52,783 − 21,998) / 21,998 | **139.94 %** | 1.3994454041 | 1.3994454041 | 1.3994454041 | +139,9 % |

Las tres fuentes coinciden hasta el décimo decimal y con las cifras redondeadas de las fases 4 y 5; VAL-01 lo comprueba en cada ejecución. No se ha cambiado ningún KPI.

Como recordaba la Fase 4, el crecimiento parte de la fase de arranque de la plataforma: enero-febrero de 2017 solo aporta el 11,23 % de los pedidos de enero-agosto de 2017.

### 6.2 Executive Overview: KPI del periodo por defecto

Con el periodo de tendencias (enero de 2017 – agosto de 2018), los KPI de la página coinciden con una consulta SQL independiente sobre la base de la Fase 5:

| KPI | Power BI (tarjeta) | SQL | VAL |
|---|---:|---:|---|
| Gross Sales Value | R$ 15,373,120.01 | 15,373,120.01 | VAL-02 |
| Delivered Orders | 96,211 | 96,211 | VAL-02 |
| Average Order Value (Total AOV) | R$ 159.79 | 159.7855 | — |
| Unique Customers | 93,104 | 93,104 | — |
| On-Time Delivery Rate | 93.21 % (95 % CI [93.05 %; 93.36 %]) | 1 − 6,530 / 96,123 = 93.2066 % | VAL-02 (96,123 entregas G′) |
| Avg Review Score | 4.09 | 4.0885 (98,330 valoraciones) | — |

El periodo se indica en el subtítulo de cabecera ("Purchase date: Jan 2017 – Aug 2018"), en el segmentador Analysis Period y en la nota al pie. El panel interanual indica que ignora los segmentadores de fecha.

**Legibilidad al 100 %.** Revisé las seis páginas capturadas a escala 1,0, además de las capturas del portfolio a escala 1,5 de `reports/figures/powerbi/`. Los textos más pequeños (notas al pie y etiquetas de eje, de 8 pt) se leen; las tablas densas, como la de vendedores, necesitan desplazamiento horizontal.

### 6.3 Revisión de presentación (12-12-2026)

Cuatro correcciones de presentación pedidas tras las pruebas de interactividad:
- **No cambian** ninguna de las 111 medidas existentes (definición, formato, carpeta y descripción comparadas con la versión anterior), ni las relaciones, los datos, las exportaciones o el SQL.
- **Añaden** 26 medidas de texto y una columna calculada de presentación, autorizada.
- **Ficheros generados que cambian:** solo `_Measures.tmdl`, `fact_orders.tmdl` y 27 visuales:
  - 19 tarjetas;
  - 6 subtítulos de periodo;
  - el Pareto;
  - la matriz.

El resto del proyecto generado es idéntico byte a byte.

| # | Corrección | Implementación | Verificación |
|---|---|---|---|
| D-15 | Tooltips de tarjeta en en-US | 25 medidas `Tooltip X` = `FORMAT([X], <formato de X>, "en-US")`. Las tarjetas las muestran con la etiqueta "X". El generador rechaza una `Tooltip X` que no use `[X]` con su mismo formato | **DAX:** 1,295 comparaciones (25 medidas × total, cada mes y cada estado). Cada texto, leído con la cultura en-US de .NET, coincide con el valor numérico redondeado; 0 discrepancias.<br>**Interfaz:** los 19 tooltips de tarjeta, recorridos con el ratón, muestran "89,593", "2,789", "18.03%", "5.0"… |
| D-16 | Subtítulo con un mes | `Label Purchase Period` divide `[Selected Period Label]` por " – " y devuelve un solo mes si ambos extremos coinciden | **DAX:** 29 contextos (cada mes y cada valor de *Analysis Period*): un mes → "Nov 2017"; ventana → "Jan 2017 – Aug 2018"; histórico → "Sep 2016 – Oct 2018"; sin pedidos → "no orders in the selection"; 0 discrepancias.<br>**Interfaz:** 2017-11 → "Purchase date: Nov 2017"; 2017-10 + 2017-11 (Ctrl+clic) → "Oct 2017 – Nov 2017" |
| D-17 | Universo del Pareto | Título "Category Revenue Pareto (top 20 categories)"; subtítulo "Cumulative share of revenue across all categories in the current period, state and seller filters"; serie "Cumulative revenue share (current filters)"; tooltip "Share of items sold (current filters)". Medidas sin cambios | **Interfaz:** sin vendedor, los mismos valores (health_beauty 9.33 %). Con el primer vendedor de la tabla seleccionado: bed_bath_table, 100.00 %, R$ 10,351.70, con la etiqueta "(current filters)" |
| D-18 | Subfilas sin etiqueta | Columna calculada `fact_orders[promise_status_label]` = `COALESCE(promise_status_at_answer, "Not applicable")` como segundo nivel. La columna original no cambia: sigue nula en 94,786 pedidos | **DAX:** las 18 celdas de la matriz (resultado × momento × estado) tienen la misma nota, las mismas valoraciones y los mismos pedidos con la columna original y con la nueva.<br>**Interfaz:** al expandir aparecen las subfilas "Not applicable" (canceled 1.80 / 5 y 1.79 / 599; late 3.72 / 1,907) y late → expired_at_answer sigue en 1.63 y 4,430 |

**Origen de los nulos (D-18).** `promise_status_at_answer` solo se calcula para las valoraciones respondidas antes de la entrega (`sql/03_marts/03_vw_order_summary.sql`): 4,431 expired_at_answer y 224 within_promise_at_answer. En el resto no aplica: 91,175 respondidas después, 2,843 sin entrega registrada y 768 pedidos sin valoración. `mart_satisfaction_by_delivery` ya usa el mismo criterio (`COALESCE(..., 'not_applicable')`).

**Validación completa.** Se ejecutó `open_dashboard.ps1 -Restart` en una sesión nueva:
- 17/17 cargas, 7/7 relaciones y 137/137 medidas sin errores;
- VAL-01 a VAL-11 e INT-01 a INT-03 superadas;
- exportaciones idénticas a la Fase 5.

La primera ejecución detectó que las 25 medidas de tooltip usaban la variable `Value`, palabra reservada de DAX. Se renombró a `SourceValue` en las fuentes y la segunda ejecución pasó entera. Entre las dos, Microsoft Store actualizó Power BI Desktop de 2.160.1151.0 a 2.160.1233.0.

**Capturas:**
- [tooltip On-Time Delivery Rate](figures/powerbi/presentation_fixes/f1_tooltip_ontime_card.png)
- [tooltip Same-Day Repeats](figures/powerbi/presentation_fixes/f1_tooltip_same_day_card.png)
- [tooltip Top 10% Sellers Share](figures/powerbi/presentation_fixes/f1_tooltip_top10_card.png)
- [subtítulo con un mes](figures/powerbi/presentation_fixes/f2_subtitle_single_month.png)
- [subtítulo con dos meses](figures/powerbi/presentation_fixes/f2_subtitle_two_months.png)
- [Pareto sin vendedor](figures/powerbi/presentation_fixes/f3_pareto_no_seller.png)
- [Pareto con vendedor](figures/powerbi/presentation_fixes/f3_pareto_with_seller.png)
- [matriz expandida](figures/powerbi/presentation_fixes/f4_matrix_expanded.png)

**Pruebas manuales.** Las 11 pruebas de [`powerbi_interaction_test_report.md`](powerbi_interaction_test_report.md) siguen siendo válidas:
- **1, 2, 4, 5, 6 y 11:** no usan ningún elemento modificado; sus cifras salen de medidas y visuales sin cambios.
- **1:** el subtítulo histórico es el mismo con la nueva medida ("Sep 2016 – Oct 2018", verificado en DAX).
- **3, 7, 8, 9 y 10** tocan elementos modificados. Se repitió en la interfaz, con el modelo nuevo, solo la parte afectada:

  | Prueba | Parte repetida |
  |---|---|
  | 3 | Subtítulo con 2017-11 |
  | 7 y 8 | Pareto sin vendedor y con el primer vendedor seleccionado |
  | 9 | Tooltips de las 19 tarjetas |
  | 10 | Matriz expandida completa (1.63 / 4,430) |

- **No repetidas:**
  - de la 3, el recuento de Total Orders y la sincronización;
  - de la 7, la selección en el segmentador Category;
  - de la 8, los KPI y la dispersión filtrados por vendedor;
  - de la 9, los tooltips de los gráficos.

  Dependen de medidas y visuales que no han cambiado, así que siguen valiendo los resultados del 07-12-2026. Si quieres una confirmación visual del texto nuevo del Pareto con el segmentador Category, la única prueba que convendría repetir es la 7.

## 7. Desviaciones respecto a la especificación

| # | Especificación | Implementado | Motivo | Estado |
|---|---|---|---|---|
| D-1 | 4.1 Pareto con filtro Top N = 20 | Top 20, y la línea usa `Category Cumulative Revenue Share (All Categories)` | Con la medida original, un filtro de visual entra en `ALLSELECTED` y la cuota acumulada llegaba al 100 % en la categoría 20. Con la medida nueva el denominador son las 74 categorías: la 20.ª muestra 84,06 %, como el mart (INT-02) | **Resuelto** en la revisión |
| D-2 | 4.4 tabla con Top N = 15 y umbral de 50 pedidos | Top 15 ordenado por `Seller Delay Rate (Eligible Sellers)`, con el filtro de umbral como protección | Power BI calcula el Top N antes que el filtro de medida del mismo visual: con la tasa normal elegía vendedores con 1-2 pedidos y la tabla quedaba vacía. La medida nueva está en blanco para los no elegibles. INT-02 confirma que son exactamente los 15 elegibles con mayor tasa | **Resuelto** en la revisión |
| D-3 | 4.4 columna `[Seller Revenue Rank]` | Columna "Revenue rank (all-time)" con `Historical Seller Revenue Rank` (opción B aprobada) | Bajo filtros de visual, `[Seller Revenue Rank]` clasifica solo entre los visibles. La medida histórica clasifica entre los 2.970 vendedores y coincide con el mart en todos (INT-02) | **Resuelto** en la revisión |
| D-12 | 3.4 Top 10 de estados con nota en subtítulo; filas de la página 3 de 250 y 254 px | Nota llevada a la nota al pie; título "Customers by State (top 10, by order location)"; fila superior de 226 px e inferior de 278 px | Solo se veían 8 de los 10 estados sin desplazamiento. Ahora se ven los 10, y la matriz de cohortes muestra una fila más | Revisión final |
| D-13 | 5.6 sin la indicación "Not affected by slicers" | Título "Population Sensitivity (Full period · not affected by slicers)" | Era el único visual de periodo completo sin esa indicación | Revisión final |
| D-14 | 6.5 leyenda "Delay rate" | Leyenda "Delay rate (G′)" | Identificar la población, como en el resto del dashboard | Revisión final |
| D-11 | Formato de números según el equipo | `settings.locale = "en-US"` en el informe; importes y ejes sin unidades abreviadas | Formato inglés en cualquier equipo sin tocar el modelo; los sufijos de unidades dependen del idioma de Desktop | Ajuste de presentación |
| D-4 | Posiciones de la fila inferior de las páginas 1, 2 y 5 | Anchos redistribuidos | Los gráficos de líneas mensuales necesitan unos 590 px para mostrar los 20 meses sin desplazamiento. En la página 5, las tablas no cabían a 140 px de alto y la nota de pedidos sin distancia tapaba el eje | Ajuste de diseño |
| D-5 | Cabecera: título de 28 px y segmentadores de 48 px | Título de 36 px y segmentadores de 52 px | Con 28 px el título mostraba barra de desplazamiento; con 48 px el segmentador recortaba su contenido | Ajuste de diseño |
| D-6 | 1.2 tarjeta de varias filas | Panel con cinco tarjetas KPI modernas | La tarjeta de varias filas clásica está en desuso, y así cada crecimiento puede ir en verde | Ajuste de diseño |
| D-7 | 1.3 anillo con leyenda | Etiquetas de categoría y porcentaje sobre el gráfico | La leyenda truncaba los nombres de los grupos | Ajuste de diseño |
| D-8 | Líneas mensuales: resaltar en lugar de filtrar | Comportamiento por defecto | Power BI no admite resaltado en gráficos de líneas; las columnas y combinados sí resaltan | Limitación de Power BI |
| D-9 | 6.4 detalle de filas por `promise_status_at_answer` | Disponible al desplegar las filas; contraída por defecto; sin total de columna | El total de columna obligaba a desplazarse en horizontal | Ajuste de diseño |
| D-10 | Subtítulos dinámicos y Top 10 de rutas | 5 medidas de texto y la columna `route_label` | Power BI necesita una medida de texto para un subtítulo dinámico, y el Top N necesita una columna que identifique cada ruta | Añadido sin cambiar valores |
| D-15 | Tooltips de las tarjetas KPI con formato del informe | 25 medidas `Tooltip <medida>` con `FORMAT(..., "en-US")` en las 19 tarjetas con tooltip | El visual de tarjeta formatea los campos de su tooltip con el idioma de Desktop ("89.853") | Revisión de presentación (12-12-2026) |
| D-16 | Subtítulo "Purchase date: …" | `[Label Purchase Period]`: "Nov 2017" con un solo mes | "Nov 2017 – Nov 2017" era redundante | Revisión de presentación (12-12-2026) |
| D-17 | Pareto "top 20 of 74 categories" / "of all categories" | Título "(top 20 categories)"; subtítulo, leyenda y tooltip con "current filters" | Con un vendedor seleccionado el denominador son sus categorías (100 % con una sola), no siempre las 74 | Revisión de presentación (12-12-2026) |
| D-18 | 6.4 segundo nivel `promise_status_at_answer` | `promise_status_label` ("Not applicable" donde el origen es nulo) | Las subfilas sin estado de promesa salían sin etiqueta | Revisión de presentación (12-12-2026), autorizada |

## 8. Pruebas manuales de interactividad

Las capturas muestran cómo se ve cada página, pero no cómo responde a los clics. Lo que el motor calcula con cada filtro ya está comprobado con INT-01 a INT-03; estas pruebas verifican el comportamiento en pantalla.

Se hacen en Power BI Desktop, con el proyecto abierto mediante `powerbi/open_dashboard.cmd`. Las cifras "históricas" requieren vaciar antes el segmentador *Analysis Period* y salen de las validaciones VAL. Para deshacer una selección en un gráfico, se vuelve a hacer clic en el mismo elemento o en una zona vacía.

| # | Dónde | Qué hacer | Qué debe ocurrir |
|---|---|---|---|
| 1 | Cualquier página, segmentador **Analysis Period** (cabecera, primero por la izquierda) | Abrir el desplegable y desmarcar "Trend window (Jan 2017 – Aug 2018)" para dejarlo vacío | El subtítulo pasa a "Purchase date: Sep 2016 – Oct 2018". Executive Overview: GSV R$ 15,419,773.75, 96,478 pedidos entregados, AOV R$ 159.83. Los gráficos mensuales siguen mostrando solo enero de 2017 – agosto de 2018. El panel "Jan–Aug 2018 vs Jan–Aug 2017" no cambia (143.36 %) |
| 2 | Mismo segmentador | Seleccionar "Outside trend window" | Los KPI muestran solo los meses fuera del periodo (267 pedidos entregados) y los gráficos mensuales quedan vacíos, porque esos meses están excluidos de las tendencias. Después, volver a "Trend window" |
| 3 | Segmentador **Year-Month** | Seleccionar 2017-11 y pasar a la página Sales & Orders | En Sales & Orders, Total Orders = 7,544 y subtítulo "Purchase date: Nov 2017". El segmentador conserva 2017-11 en todas las páginas (sincronización). Los gráficos mensuales muestran un solo mes. Después, borrar la selección |
| 4 | Segmentador **Customer State**, con *Analysis Period* vacío | Buscar y seleccionar SP | Página 6: Payment Value R$ 5,998,226.96 y Reviews 41,472. Página 5: Deliveries (G′) 40,427. La selección se mantiene en todas las páginas. Después, borrar la selección |
| 5 | Página 5, gráfico "Delay Rate by Customer State" | Clic en la barra AL | La línea mensual y los KPI de la página se filtran a AL. "Top Routes by Volume (Full period)" y "Population Sensitivity (Full period…)" no cambian |
| 6 | Página 2, gráfico "Orders by Status" | Clic en la barra canceled | La tarjeta Total Orders muestra los pedidos cancelados y el gráfico mensual resalta su parte. Los ingresos y el AOV quedan en blanco, porque solo cuentan pedidos entregados |
| 7 | Página 4, segmentador **Category** (en la fila de KPI) | Seleccionar health_beauty | Product Revenue, Items Sold y Sellers with Sales cambian (con *Analysis Period* vacío, Product Revenue = R$ 1,233,131.72). El Pareto muestra solo esa categoría, con "Cumulative revenue share (current filters)" de 9.33 % en el histórico (el segmentador Category no reduce el denominador). La curva "Seller Revenue Concentration (Full period)" no cambia. En las páginas 1, 2, 5 y 6, los KPI de pedidos y pagos no cambian: el segmentador Category no está sincronizado y la relación de producto no filtra pedidos ni pagos |
| 8 | Página 4, tabla "Top 15 Sellers by Delay Rate" | Clic en la primera fila | La dispersión y los KPI de la página se filtran a ese vendedor. Su columna "Revenue rank (all-time)" sigue mostrando 274: es la posición histórica y no depende de los filtros |
| 9 | Tooltips | Pasar el ratón por la tarjeta On-Time Delivery Rate (página 1), una barra de "Delay Rate by Customer State" (página 5) y una barra de "Payment Methods" (página 6) | Se muestran numerador y denominador, en formato en-US: On-Time Deliveries (G′) y Deliveries (G′) ("89,593" y "96,123" en el periodo por defecto); Deliveries (G′), Late Deliveries (G′) y la mediana de días; Payment Records, Payment Value y Orders with Payments |
| 10 | Página 6, matriz "Satisfaction by Delivery Outcome and Review Timing", con *Analysis Period* vacío | Icono **Expandir todo un nivel** (dos flechas hacia abajo) en la cabecera del visual | Aparece el nivel "Promise status at answer": expired_at_answer, within_promise_at_answer y "Not applicable". En late → answered_before_delivery → expired_at_answer: nota media 1.63 y 4,430 valoraciones |
| 11 | Página 3, curva y matriz de retención | Cambiar Analysis Period o Customer State, y hacer clic en una barra de "Customers by State" | "Retention Curve (Full period)" y "Cohort Retention Matrix (Full period)" no cambian |

## 9. Estado de las decisiones

Las tres decisiones de la entrega 2 están resueltas según tu revisión:
- **Pareto Top 20:** con la cuota acumulada sobre las 74 categorías.
- **Top 15 real de vendedores elegibles.**
- **Ranking histórico de ingresos:** opción B.

No queda ninguna decisión analítica pendiente. La Fase 6 sigue abierta hasta tu revisión.

## 10. Limitaciones

- **Idioma de la interfaz:** la configuración regional del informe fija el formato de números y fechas, pero el texto "Todas" (*All*) de los segmentadores lo pone Power BI Desktop según su propio idioma. Cambiarlo exigiría modificar el idioma de Desktop, una preferencia del usuario que no he tocado. En la captura se ve "Todas"; en un Desktop o navegador en inglés, "All".
- **Top N con empates:** los filtros Top N incluyen todos los empatados en la última posición; con los datos actuales no hay empates en los puestos 15 ni 20 (INT-02 cuenta 15 y 20 filas).
- **Identificadores de vendedor:** tienen 32 caracteres y la lista de vendedores necesita desplazamiento horizontal para ver todas las columnas.
- **Memoria del equipo:** con poca memoria libre, el renderizado de las páginas tarda. En una prueba Desktop se quedó parado en la pantalla de inicio y hubo que repetir.
- **Bridge en vista previa:** las capturas usan Power BI Desktop Bridge, en vista previa. La validación DAX no depende de él.
- **PBIX:** no se ha generado, como se pidió.

## 11. Archivos

| Archivo | Contenido |
|---|---|
| `powerbi/tools/report_pages.py` | Definición de las 6 páginas: visuales, filtros, formato e interacciones |
| `powerbi/tools/build_pbip.py` | Genera el proyecto; comprueba que cada campo usado por un visual existe en el modelo y que cada `Tooltip X` usa el formato de X en en-US; define la columna calculada `promise_status_label` |
| `powerbi/tools/open_dashboard.ps1` / `capture_pages.ps1` | Abrir, actualizar, validar y capturar / recapturar una sesión abierta |
| `powerbi/dax/measures.dax` | 106 medidas KPI: las 102 aprobadas, sin cambios, y las 4 de la revisión |
| `powerbi/dax/display_measures.dax` | 31 medidas de texto: subtítulos, notas y tooltips de tarjetas |
| `powerbi/dax/interaction_checks.dax` | INT-01 a INT-03 |
| `powerbi/power_query/10_mart_route_logistics.pq` | Columna de presentación `route_label` |
| `powerbi/olist_dashboard.Report/` | Informe PBIR generado (6 páginas, 107 visuales) |
| `reports/figures/powerbi/*.png` | Capturas de las 6 páginas |
| `reports/figures/powerbi/presentation_fixes/*.png` | Capturas de las correcciones del 12-12-2026 |
| `reports/powerbi_interaction_test_report.md` | Ejecución automatizada de las 11 pruebas de interactividad |
| `reports/powerbi_validation_report.md` / `.csv` | Resultado de la última validación |
