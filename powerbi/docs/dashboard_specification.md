# Especificación visual del dashboard (6 páginas)

Especificación para construir las páginas en Power BI Desktop. Todo el texto visible del dashboard está en **inglés**: títulos, etiquetas, tooltips y notas. Los nombres de medida coinciden con `dax/measures.dax`.

## 1. Reglas comunes

**Lienzo.** 1280 × 720 px (16:9). Fondo de página `#F4F6F9` y visuales sobre tarjetas blancas con borde `#E1E5EA` y radio de 8 px (tema `olist_portfolio_theme.json`). Las posiciones se dan en píxeles (x, y, ancho, alto) sobre una cuadrícula de 8 px.

**Bandas fijas en todas las páginas:**

| Elemento | Posición (x, y, w, h) | Contenido |
|---|---|---|
| Título de la página | 16, 8, 560, 28 | Cuadro de texto, Segoe UI Semibold 18 pt, `#1F3A5F` |
| Subtítulo | 16, 36, 560, 20 | Tarjeta con `[Selected Period Label]` precedida de "Purchase date: " (9 pt, `#6C757D`) |
| Segmentador 1 | 640, 8, 200, 48 | **Analysis Period** (`dim_date[analysis_period]`), lista desplegable, selección única opcional |
| Segmentador 2 | 852, 8, 200, 48 | **Year-Month** (`dim_date[year_month]`), lista desplegable con selección múltiple |
| Segmentador 3 | 1064, 8, 200, 48 | **Customer State** (`fact_orders[customer_state]`), lista desplegable con selección múltiple y búsqueda |
| Fila de KPI | 6 tarjetas de 200 × 96 en y = 64; x = 16, 226, 436, 646, 856, 1066 | Ver cada página |
| Área principal | 16, 172, 1250, 516 | Visuales de la página |
| Nota al pie | 16, 694, 1250, 20 | Población y denominadores de la página (8 pt, `#6C757D`) |

**Segmentadores (D2).**
- *Analysis Period* parte con **"Trend window (Jan 2017 – Aug 2018)"** seleccionado. Sin selección se muestra el histórico completo.
- Los tres segmentadores se **sincronizan** en las seis páginas (*Vista > Sincronizar segmentadores*).
- El de categoría solo existe en la página 4.
- No hay segmentadores de producto ni de vendedor en las páginas con pagos.

**Visuales de tendencia (D1).** Todos los visuales con eje mensual llevan el filtro de visual `dim_date[is_in_trend_period] = 1`. Las tendencias nunca muestran 2016 ni septiembre-octubre de 2018, aunque el segmentador esté vacío.

**Visuales de periodo completo.** Los que usan un mart (cohortes, rutas, poblaciones y curva de Pareto de vendedores) no responden a los segmentadores.
- Su título termina en **"(Full period)"**.
- Su nota al pie dice "Not affected by slicers".
- En *Formato > Editar interacciones*, la interacción desde los segmentadores hacia ellos se pone en *Ninguna*.

**KPI de historial completo.** Las medidas `Historical …` ignoran todos los filtros. Su tarjeta lleva la etiqueta **"Historical (all periods)"**.

**Tooltips.** Todas las tasas muestran su numerador y su denominador. Los intervalos de confianza se muestran como `[low; high]`. Los valores monetarios llevan el prefijo `R$`.

**Interacciones.** Se mantiene el filtrado cruzado por defecto entre los visuales de hechos. En los gráficos de líneas mensuales se usa *resaltar* en lugar de *filtrar*, para no perder la serie completa.

**Asociaciones.** Las comparaciones por ruta, distancia, momento de la valoración y vendedor son descriptivas. Las notas al pie lo dicen expresamente; los títulos no usan verbos causales ("drives", "causes", "impact of").

---

## Página 1 · Executive Overview

**Pregunta:** How is the business performing overall?

**KPI (y = 64):**

| x | Título | Medida | Subtítulo o tooltip |
|---:|---|---|---|
| 16 | Gross Sales Value | `[Gross Sales Value]` | Tooltip: `[Product Revenue]`, `[Freight Revenue]` |
| 226 | Delivered Orders | `[Delivered Orders]` | Tooltip: `[Total Orders]`, `[Delivered Orders Share]` |
| 436 | Total AOV | `[Total AOV]` | Tooltip: `[Product AOV]` |
| 646 | Unique Customers | `[Unique Customers]` | Tooltip: "Customers with at least one delivered order" |
| 856 | On-Time Delivery Rate | `[On-Time Delivery Rate]` | Subtítulo: "95% CI " & `[On-Time Delivery Rate CI Low]` & "–" & `[On-Time Delivery Rate CI High]` |
| 1066 | Avg Review Score | `[Avg Review Score]` | Tooltip: `[Reviews (Latest)]` |

**Visuales:**

| # | Posición | Tipo | Título | Campos | Tooltip y notas |
|---|---|---|---|---|---|
| 1.1 | 16, 172, 820, 300 | Gráfico de líneas y columnas | Monthly Gross Sales Value | Eje `dim_date[year_month]`; columnas `[Gross Sales Value]`; línea `[GSV 3M Moving Average]`; filtro `is_in_trend_period = 1` | `[Delivered Orders]`, `[Total AOV]`, `[GSV MoM Growth]` |
| 1.2 | 848, 172, 418, 300 | Tarjeta de varias filas | Jan–Aug 2018 vs Jan–Aug 2017 | `[GSV Jan-Aug 2017]`, `[GSV Jan-Aug 2018]`, `[GSV YoY Growth Jan-Aug]`, `[Orders YoY Growth Jan-Aug]`, `[Delivered Orders YoY Growth Jan-Aug]` | Nota: "Comparable periods; ignores date slicers" |
| 1.3 | 16, 484, 400, 204 | Anillo (3 segmentos) | Order Outcome | Leyenda `fact_orders[status_group]`; valores `[Total Orders]` | `[Orders Share by Status Group]` |
| 1.4 | 428, 484, 400, 204 | Barras apiladas al 100 % | Revenue Composition | Valores `[Product Revenue]`, `[Freight Revenue]` | `[Freight Share of GSV]` |
| 1.5 | 840, 484, 426, 204 | Gráfico de líneas | Monthly On-Time Delivery Rate | Eje `year_month`; línea `[On-Time Delivery Rate]`; filtro `is_in_trend_period = 1` | `[On-Time Deliveries (G')]`, `[Deliveries (G')]` |

**Nota al pie:** "Revenue = delivered orders (price + freight). On-time rate = population G′ (delivered orders excluding delivery-date inconsistencies). Reviews = latest review per order."

---

## Página 2 · Sales & Orders

**Pregunta:** How do orders, revenue and order value evolve?

**KPI:** `Total Orders`, `Delivered Orders Share`, `Product Revenue`, `Freight Revenue`, `Product AOV`, `Items Sold`.

**Visuales:**

| # | Posición | Tipo | Título | Campos | Tooltip y notas |
|---|---|---|---|---|---|
| 2.1 | 16, 172, 820, 260 | Gráfico de líneas y columnas | Monthly Orders and Revenue Growth | Eje `year_month`; columnas `[Total Orders]`, `[Delivered Orders]`; línea en eje secundario `[GSV MoM Growth]`; filtro de tendencia | `[Canceled or Unavailable Orders]`, `[GSV Previous Month]` |
| 2.2 | 848, 172, 418, 260 | Barras horizontales | Orders by Status | Eje `fact_orders[order_status]`; valor `[Total Orders]`; orden descendente | `[Orders Share by Status Group]` |
| 2.3 | 16, 444, 410, 244 | Columnas agrupadas | Order Value Distribution | Eje `order_value_bands[order_value_band]` (ordenado por `band_order`); valor `[Delivered Orders in Value Band]` | `[GSV in Value Band]`. Nota: "Bands of gross sales value per delivered order" |
| 2.4 | 438, 444, 410, 244 | Columnas | Items per Order | Eje `fact_orders[items_group]`; valor `[Delivered Orders]` | `[Gross Sales Value]`, `[Total AOV]` |
| 2.5 | 860, 444, 406, 244 | Gráfico de líneas | Monthly Average Order Value | Eje `year_month`; líneas `[Total AOV]`, `[Product AOV]`; filtro de tendencia | `[Delivered Orders]` |

**Nota al pie:** "Order counts include all statuses unless stated. Revenue and AOV use delivered orders only. MoM growth is shown only when both months are in the trend window."

---

## Página 3 · Customer Analytics

**Pregunta:** Who buys, do they return, and how fast does retention decay?

**KPI:**

| x | Título | Medida | Etiqueta |
|---:|---|---|---|
| 16 | Unique Customers | `[Unique Customers]` | Selected period |
| 226 | New Customers | `[New Customers]` | Selected period |
| 436 | Repeat Customer Rate | `[Repeat Customer Rate (Selected Period)]` | "Selected period" (tooltip `[Repeat Customers (Selected Period)]`) |
| 646 | Historical Repeat Rate | `[Historical Repeat Customer Rate]` | **"Historical (all periods)"** (tooltip `[Historical Repeat Customers]`, `[Historical Customers with Delivered Orders]`) |
| 856 | Same-Day Repeats | `[Historical Same-Day Repeat Share]` | "Historical: share of repeat customers" (tooltip `[Historical Same-Day Repeat Customers]`, `[Historical Other-Day Repeat Customers]`) |
| 1066 | GSV per Customer | `[GSV per Customer]` | Selected period |

**Visuales:**

| # | Posición | Tipo | Título | Campos | Tooltip y notas |
|---|---|---|---|---|---|
| 3.1 | 16, 172, 620, 250 | Columnas apiladas + línea | New vs Returning Customers | Eje `year_month`; columnas `[New Customers]`, `[Returning Customers]`; línea `[Returning Customers Share]`; filtro de tendencia | `[Active Customers (Monthly Sum)]` |
| 3.2 | 648, 172, 618, 250 | Gráfico de líneas | Retention Curve (Full period) | Eje `mart_cohort_retention[months_since_first_purchase]` (1-12); valor `[Cohort Retention]`; filtros `is_cohort_in_trend_period = 1` y `months_since_first_purchase` entre 1 y 12 | `[Cohort Customers]`. Nota: "Weighted by customers; only cohorts that can observe each month" |
| 3.3 | 16, 434, 820, 254 | Matriz con escala de color | Cohort Retention Matrix (Full period) | Filas `mart_cohort_retention[cohort_month]`; columnas `months_since_first_purchase` (1-12); valores `[Cohort Retention]`; filtro `is_cohort_in_trend_period = 1` | Escala de color de `#EEF3F8` a `#1F3A5F`. Las celdas aún no observables quedan vacías |
| 3.4 | 848, 434, 418, 254 | Barras horizontales (top 10) | Customers by State | Eje `fact_orders[customer_state]`; valor `[Unique Customers]`; filtro Top N = 10 por `[Unique Customers]` | `[Gross Sales Value]`. Nota: "Customers with delivered orders, by order location; a customer with orders in two states counts in both" |

**Nota al pie:** "Customer = unique person (customer_unique_id). Repeat = 2+ delivered orders. Historical KPIs ignore slicers. Cohort = month of first delivered order; same-month repeat purchases stay in month 0."

---

## Página 4 · Product & Seller Performance

**Pregunta:** Which categories and sellers drive revenue, and which sellers under-perform?

**Segmentador adicional:** **Category**, `dim_product[category_label]` (lista desplegable con búsqueda), en la posición del sexto KPI (1066, 64, 200, 96). Solo filtra artículos y métricas de vendedor; no se sincroniza con otras páginas.

**KPI (5 tarjetas):** `Product Revenue`, `Items Sold`, `Avg Item Price`, `Sellers with Sales` y `Top 10% Sellers Revenue Share`. Esta última lleva como subtítulo: `[Sellers to Reach 80% Revenue]` & " sellers reach 80% of revenue"; tooltip `[Sellers to Reach 80% Revenue Share]` y `[Top 20% Sellers Revenue Share]`.

**Visuales:**

| # | Posición | Tipo | Título | Campos | Tooltip y notas |
|---|---|---|---|---|---|
| 4.1 | 16, 172, 620, 250 | Líneas y columnas | Category Revenue Pareto | Eje `dim_product[category_label]`, ordenado por `[Product Revenue]` descendente; columnas `[Product Revenue]`; línea `[Category Cumulative Revenue Share]`; filtro Top N = 20 | `[Category Revenue Rank]`, `[Items Sold]`, `[Items Sold Share]`, `[Delivered Orders (Item Context)]` |
| 4.2 | 648, 172, 618, 250 | Gráfico de líneas | Seller Revenue Concentration (Full period) | Eje `mart_seller_performance[revenue_rank]`; valor `cumulative_revenue_share_pct` (no resumir; mostrar como porcentaje sobre 100) | Nota: "2,970 sellers with delivered sales; ties share rank and cumulative share" |
| 4.3 | 16, 434, 620, 254 | Dispersión | Seller Punctuality vs Satisfaction | Detalles `dim_seller[seller_id]`; X `[Seller Delay Rate]`; Y `[Seller Avg Review Score]`; tamaño `[Product Revenue]`; filtros de visual `[Seller Meets Punctuality Threshold] = 1` y `[Seller Meets Satisfaction Threshold] = 1` | `[Seller Deliveries (G', Single Seller)]`, `[Seller Delay Rate CI Low]`, `[Seller Delay Rate CI High]`, `[Seller Reviews (Single Seller)]`. Nota: "Sellers with 50+ single-seller orders and 50+ reviews" |
| 4.4 | 648, 434, 618, 254 | Tabla | Sellers with Highest Delay Rate | `dim_seller[seller_id]`, `dim_seller[seller_state]`, `[Seller Deliveries (G', Single Seller)]`, `[Seller Delay Rate]`, `[Seller Delay Rate CI Low]`, `[Seller Delay Rate CI High]`, `[Seller Median Delivery Days (E)]`, `[Seller Avg Review Score]`, `[Seller Reviews (Single Seller)]`, `[Product Revenue]`, `[Seller Revenue Rank]`; filtro `[Seller Meets Punctuality Threshold] = 1`; Top N = 15 por `[Seller Delay Rate]` | Barras de datos en `[Seller Delay Rate]`. Nota: "Ranking limited to sellers with 50+ single-seller G′ orders" |

**Nota al pie:** "Revenue = price of delivered items. Seller punctuality and satisfaction use single-seller orders only (thresholds: 50 orders / 50 reviews, with Wilson 95% CI). Revenue concentration includes all sellers with sales. Rankings use amounts rounded to the cent; ties share their position."

---

## Página 5 · Geography & Logistics

**Pregunta:** Where and when does delivery performance deteriorate?

**KPI:**

| x | Título | Medida | Subtítulo o tooltip |
|---:|---|---|---|
| 16 | Delay Rate | `[Delay Rate]` | Subtítulo: "95% CI " & `[Delay Rate CI Low]` & "–" & `[Delay Rate CI High]` |
| 226 | On-Time Delivery Rate | `[On-Time Delivery Rate]` | Subtítulo: "95% CI " & `[On-Time Delivery Rate CI Low]` & "–" & `[On-Time Delivery Rate CI High]` |
| 436 | Median Delivery Time | `[Median Delivery Time (E)]` | "days"; tooltip `[Orders (E)]` |
| 646 | Avg Delivery Time | `[Avg Delivery Time (E)]` | "days" |
| 856 | Median Promised Time | `[Median Estimated Delivery Time (E)]` | "days" |
| 1066 | Deliveries (G′) | `[Deliveries (G')]` | Tooltip `[Late Deliveries (G')]`, `[Delay Rate (G Sensitivity)]` |

Los intervalos de las dos primeras tarjetas son distintos y se muestran por separado: el de la Delay Rate es [6,62 %; 6,94 %] y el de la puntualidad, [93,06 %; 93,38 %].

**Visuales:**

| # | Posición | Tipo | Título | Campos | Tooltip y notas |
|---|---|---|---|---|---|
| 5.1 | 16, 172, 620, 240 | Gráfico de líneas | Monthly Delay Rate (95% CI) | Eje `year_month`; líneas `[Delay Rate]` (continua), `[Delay Rate CI Low]` y `[Delay Rate CI High]` (discontinuas, grises); filtro de tendencia | `[Late Deliveries (G')]`, `[Deliveries (G')]`, `[Median Delivery Time (E)]` |
| 5.2 | 648, 172, 618, 240 | Barras horizontales | Delay Rate by Customer State | Eje `fact_orders[customer_state]`; valor `[Delay Rate]`, orden descendente | `[Deliveries (G')]`, `[Late Deliveries (G')]`, `[Median Delivery Time (E)]`. Formato condicional: gris claro si `[Deliveries (G')] < 150` ("small sample") |
| 5.3 | 16, 424, 300, 264 | Tabla | Same-State vs Inter-State | Filas `fact_orders[shipping_scope]` (filtro: no en blanco); valores `[Delivered Orders (Single Seller)]`, `[Avg Order Freight (Single Seller)]`, `[Deliveries (G', Single Seller)]`, `[Delay Rate (Single Seller)]`, `[Median Delivery Time (E)]` | Nota: "Single-seller orders only; descriptive association" |
| 5.4 | 328, 424, 440, 264 | Líneas y columnas | Delay Rate by Distance Band | Eje `fact_orders[distance_band]` (ordenado por `distance_band_order`; filtro: no en blanco); columnas `[Delay Rate (Single Seller)]`; línea `[Median Delivery Time (E)]` | `[Deliveries (G', Single Seller)]`, `[Late Deliveries (G', Single Seller)]`. Nota con tarjeta pequeña: "Orders without distance: " & `[Deliveries without Distance (G', Single Seller)]` |
| 5.5 | 780, 424, 486, 140 | Tabla | Top Routes by Volume (Full period) | `mart_route_logistics`: `seller_state`, `customer_state`, `delivered_orders`, `mean_order_freight`, `late_rate_pct_g_prime`, `median_delivery_days_e`; Top 10 por `delivered_orders` | Nota: "Not affected by slicers" |
| 5.6 | 780, 572, 486, 116 | Tabla | Population Sensitivity (Full period) | `mart_logistics_populations`: `population`, `population_use`, `late_orders`, `delivered_orders`, `late_rate_pct`, `ci95_low_pct`, `ci95_high_pct` | Ordenada por `population_order` |

**Nota al pie:** "Punctuality = population G′; durations = population E (valid deliveries up to 60 days). Lateness compares calendar days with the promised date. Route, scope and distance results use single-seller orders and are descriptive associations, not causal effects."

---

## Página 6 · Payments & Customer Satisfaction

**Pregunta:** How do customers pay, and how satisfied are they?

**KPI:**

| x | Título | Medida | Etiqueta o tooltip |
|---:|---|---|---|
| 16 | Payment Value | `[Payment Value]` | Subtítulo: "Payments, not sales" |
| 226 | Installment Rate | `[Installment Rate]` | Tooltip `[Installment Payments]`, `[Card Payments (Valid Installments)]` |
| 436 | Avg Installments | `[Avg Installments]` | "Credit card, valid installments" |
| 646 | Reviews | `[Reviews (Latest)]` | "Latest review per order" |
| 856 | Avg Review Score | `[Avg Review Score]` | Tooltip `[Median Review Score]` |
| 1066 | 1-Star Reviews | `[1-Star Review Share]` | Tooltip `[5-Star Review Share]` |

**Visuales:**

| # | Posición | Tipo | Título | Campos | Tooltip y notas |
|---|---|---|---|---|---|
| 6.1 | 16, 172, 400, 250 | Barras agrupadas | Payment Methods | Eje `fact_payments[payment_type]`; valores `[Payment Value Share]`, `[Orders Using Method Share]` | `[Payment Records]`, `[Payment Value]`, `[Orders with Payments]`. Nota: "An order using two methods counts in both" |
| 6.2 | 428, 172, 400, 250 | Columnas | Credit Card Installments | Eje `fact_payments[installments_group]`; valor `[Card Payments Share]` | `[Card Payments (Valid Installments)]` |
| 6.3 | 840, 172, 426, 250 | Columnas | Review Score Distribution | Eje `fact_reviews[review_score]`; valor `[Review Share]` | `[Reviews (Latest)]` |
| 6.4 | 16, 434, 620, 254 | Matriz | Satisfaction by Delivery Outcome and Review Timing | Filas `fact_orders[delivery_outcome]`; columnas `fact_orders[review_timing]`; valores `[Avg Review Score]`, `[Reviews (Latest)]`; detalle de filas por `fact_orders[promise_status_at_answer]` | Escala de color de `#D1495B` a `#2E8B57`. Nota: "Descriptive groups. For reviews answered before delivery, the final outcome was not yet known to the customer" |
| 6.5 | 648, 434, 618, 254 | Gráfico de líneas (dos ejes) | Monthly Review Score vs Delay Rate | Eje `year_month`; línea `[Avg Review Score]` (eje principal); línea `[Delay Rate]` (eje secundario); filtro de tendencia | `[Reviews (Latest)]`, `[Deliveries (G')]`. Nota: "Temporal association, not causation" |

**Nota al pie:** "Payment value describes how orders are paid and is never used as revenue. Satisfaction uses the latest review per order (all order statuses). Installment analysis excludes 2 records with invalid installments."

---

## 2. Comprobaciones antes de dar una página por terminada

1. Los números de las tarjetas, con los segmentadores vacíos, coinciden con VAL-01 (histórico). Con "Trend window" seleccionado, coinciden con VAL-02.
2. Ningún visual de tendencia muestra 2016 ni septiembre-octubre de 2018.
3. Los visuales de periodo completo no cambian al mover los segmentadores y llevan "(Full period)" en el título.
4. Toda tasa tiene su numerador y su denominador en el tooltip.
5. El texto del dashboard está en inglés y los importes llevan `R$`.
6. Accesibilidad: cada visual tiene un texto alternativo (*Formato > General > Texto alternativo*) que resume su mensaje, y el color no es el único medio para distinguir las series.
