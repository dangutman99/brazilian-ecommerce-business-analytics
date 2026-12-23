# Catálogo de medidas DAX

> Archivo generado por `powerbi/tools/build_pbip.py` a partir de `dax/measures.dax`. No editar a mano.

Todas las medidas están en la tabla `_Measures` del modelo: **106 medidas KPI** (`dax/measures.dax`, validadas en la entrega 1) y **31 medidas de presentación** (`dax/display_measures.dax`, carpeta `99 Display Labels`), que solo componen textos de subtítulos a partir de medidas KPI y no calculan ningún indicador.

- **Nombres duplicados:** ninguno (el generador se detiene si los hay).
- **Expresiones idénticas:** ninguna.
- **Referencias a medidas inexistentes:** ninguna (el generador se detiene si las hay).

## Formatos

| Formato | Uso |
|---|---|
| `"R$ "#,0.00` | Importes en reales, con 2 decimales |
| `#,0` | Recuentos |
| `0.00%` | Tasas y cuotas: la medida devuelve una fracción (0,0678 → 6,78 %) |
| `0.00` / `0.0` | Medias y medianas |
| `0` | Rankings e indicadores 0/1 |
| texto | Medida de texto, sin cadena de formato |

Power BI muestra los separadores decimales y de miles según la configuración regional de quien ve el informe.

## Resumen por carpeta

| Carpeta | Medidas |
|---|---:|
| 01 Commercial | 16 |
| 02 Trends & Growth | 12 |
| 03 Customers | 17 |
| 04 Products & Sellers | 24 |
| 05 Logistics | 21 |
| 06 Payments | 10 |
| 07 Satisfaction | 6 |
| 99 Display Labels | 31 |

## 01 Commercial

| # | Medida | Formato | Definición (población, numerador / denominador) |
|---:|---|---|---|
| 1 | `Product Revenue` | `"R$ "#,0.00` | Artículos de pedidos delivered (D2) |
| 2 | `Freight Revenue` | `"R$ "#,0.00` | Artículos de pedidos delivered (D2) |
| 3 | `Gross Sales Value` | `"R$ "#,0.00` | Product Revenue + Freight Revenue (D2) |
| 4 | `Delivered Orders` | `#,0` | Pedidos delivered (filtros de pedido, fecha, estado del cliente y persona) |
| 5 | `Delivered Orders (Item Context)` | `#,0` | Pedidos delivered con artículos en el contexto (usar en páginas con filtros de producto o vendedor) |
| 6 | `Product AOV` | `"R$ "#,0.00` | Product Revenue / Delivered Orders (solo a nivel de pedido) |
| 7 | `Total AOV` | `"R$ "#,0.00` | Gross Sales Value / Delivered Orders (solo a nivel de pedido) |
| 8 | `Freight Share of GSV` | `0.00%` | Freight Revenue / Gross Sales Value |
| 9 | `Items Sold` | `#,0` | Artículos de pedidos delivered |
| 10 | `Avg Item Price` | `"R$ "#,0.00` | Product Revenue / Items Sold |
| 11 | `Total Orders` | `#,0` | Pedidos de cualquier estado |
| 12 | `Delivered Orders Share` | `0.00%` | Delivered Orders / Total Orders |
| 13 | `Canceled or Unavailable Orders` | `#,0` | Pedidos canceled o unavailable |
| 14 | `Orders Share by Status Group` | `0.00%` | Pedidos del grupo / pedidos del contexto sin el desglose por grupo |
| 15 | `Delivered Orders in Value Band` | `#,0` | Pedidos delivered cuyo Gross Sales Value cae en el tramo de order_value_bands (q1_5) |
| 16 | `GSV in Value Band` | `"R$ "#,0.00` | Gross Sales Value de los pedidos delivered del tramo |

<details><summary>Expresiones DAX</summary>

**Product Revenue**

```dax
CALCULATE ( SUM ( fact_order_items[price] ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) )
```

**Freight Revenue**

```dax
CALCULATE ( SUM ( fact_order_items[freight_value] ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) )
```

**Gross Sales Value**

```dax
[Product Revenue] + [Freight Revenue]
```

**Delivered Orders**

```dax
CALCULATE ( COUNTROWS ( fact_orders ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) )
```

**Delivered Orders (Item Context)**

```dax
CALCULATE ( DISTINCTCOUNT ( fact_order_items[order_id] ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) )
```

**Product AOV**

```dax
DIVIDE ( CONVERT ( [Product Revenue], DOUBLE ), [Delivered Orders] )
```

**Total AOV**

```dax
DIVIDE ( CONVERT ( [Gross Sales Value], DOUBLE ), [Delivered Orders] )
```

**Freight Share of GSV**

```dax
DIVIDE ( [Freight Revenue], [Gross Sales Value] )
```

**Items Sold**

```dax
CALCULATE ( COUNTROWS ( fact_order_items ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) )
```

**Avg Item Price**

```dax
DIVIDE ( CONVERT ( [Product Revenue], DOUBLE ), [Items Sold] )
```

**Total Orders**

```dax
COUNTROWS ( fact_orders )
```

**Delivered Orders Share**

```dax
DIVIDE ( [Delivered Orders], [Total Orders] )
```

**Canceled or Unavailable Orders**

```dax
CALCULATE ( COUNTROWS ( fact_orders ), KEEPFILTERS ( fact_orders[order_status] IN { "canceled", "unavailable" } ) )
```

**Orders Share by Status Group**

```dax
DIVIDE ( [Total Orders], CALCULATE ( [Total Orders], ALLSELECTED ( fact_orders[status_group] ), ALLSELECTED ( fact_orders[order_status] ) ) )
```

**Delivered Orders in Value Band**

```dax
VAR LowerBound = SELECTEDVALUE ( order_value_bands[lower_bound] )
VAR UpperBound = SELECTEDVALUE ( order_value_bands[upper_bound] )
VAR OrdersInContext =
    CALCULATETABLE ( VALUES ( fact_orders[order_id] ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) )
RETURN
    IF (
        HASONEVALUE ( order_value_bands[band_order] ),
        COUNTROWS (
            FILTER (
                OrdersInContext,
                VAR OrderValue = [Gross Sales Value]
                RETURN OrderValue > LowerBound && ( ISBLANK ( UpperBound ) || OrderValue <= UpperBound )
            )
        ),
        [Delivered Orders]
    )
```

**GSV in Value Band**

```dax
VAR LowerBound = SELECTEDVALUE ( order_value_bands[lower_bound] )
VAR UpperBound = SELECTEDVALUE ( order_value_bands[upper_bound] )
VAR OrdersInContext =
    CALCULATETABLE ( VALUES ( fact_orders[order_id] ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) )
RETURN
    IF (
        HASONEVALUE ( order_value_bands[band_order] ),
        SUMX (
            FILTER (
                ADDCOLUMNS ( OrdersInContext, "@OrderValue", [Gross Sales Value] ),
                [@OrderValue] > LowerBound && ( ISBLANK ( UpperBound ) || [@OrderValue] <= UpperBound )
            ),
            [@OrderValue]
        ),
        [Gross Sales Value]
    )
```

</details>

## 02 Trends & Growth

| # | Medida | Formato | Definición (población, numerador / denominador) |
|---:|---|---|---|
| 1 | `GSV Previous Month` | `"R$ "#,0.00` | GSV del mes anterior; en blanco si el mes actual o el anterior quedan fuera del periodo de tendencias |
| 2 | `GSV MoM Growth` | `0.00%` | (GSV − GSV del mes anterior) / GSV del mes anterior |
| 3 | `GSV 3M Moving Average` | `"R$ "#,0.00` | Media de los 3 últimos meses; solo si los 3 están en el periodo de tendencias (como el mart) |
| 4 | `GSV Cumulative (Trend Window)` | `"R$ "#,0.00` | GSV acumulado desde 2017-01 hasta el último día del contexto, dentro del periodo de tendencias |
| 5 | `GSV Same Month Last Year` | `"R$ "#,0.00` | GSV del mismo mes del año anterior, si ambos meses están en el periodo de tendencias |
| 6 | `GSV YoY Growth` | `0.00%` | Crecimiento frente al mismo mes del año anterior (solo meses de 2018) |
| 7 | `GSV Jan-Aug 2017` | `"R$ "#,0.00` | GSV de enero-agosto de 2017 (comparación interanual de q1_3; ignora los filtros de fecha) |
| 8 | `GSV Jan-Aug 2018` | `"R$ "#,0.00` | GSV de enero-agosto de 2018 |
| 9 | `GSV YoY Growth Jan-Aug` | `0.00%` | Crecimiento interanual comparable del GSV (enero-agosto) |
| 10 | `Orders YoY Growth Jan-Aug` | `0.00%` | Crecimiento interanual comparable de los pedidos de cualquier estado (enero-agosto) |
| 11 | `Delivered Orders YoY Growth Jan-Aug` | `0.00%` | Crecimiento interanual comparable de los pedidos delivered (enero-agosto) |
| 12 | `Selected Period Label` | `texto` | Etiqueta del periodo seleccionado para subtítulos ("Jan 2017 – Aug 2018") |

<details><summary>Expresiones DAX</summary>

**GSV Previous Month**

```dax
VAR CurrentInTrend = MIN ( dim_date[is_in_trend_period] )
RETURN
    IF (
        HASONEVALUE ( dim_date[year_month] ) && CurrentInTrend = 1,
        CALCULATE (
            [Gross Sales Value],
            DATEADD ( dim_date[date_key], -1, MONTH ),
            dim_date[is_in_trend_period] = 1
        )
    )
```

**GSV MoM Growth**

```dax
VAR PreviousValue = [GSV Previous Month]
RETURN IF ( NOT ISBLANK ( PreviousValue ), DIVIDE ( [Gross Sales Value] - PreviousValue, PreviousValue ) )
```

**GSV 3M Moving Average**

```dax
VAR FirstDay = MIN ( dim_date[date_key] )
VAR LastDay = MAX ( dim_date[date_key] )
VAR Window = DATESBETWEEN ( dim_date[date_key], EDATE ( FirstDay, -2 ), LastDay )
VAR MonthsInTrend =
    CALCULATE ( DISTINCTCOUNT ( dim_date[year_month] ), Window, dim_date[is_in_trend_period] = 1 )
RETURN
    IF (
        HASONEVALUE ( dim_date[year_month] ) && MonthsInTrend = 3,
        DIVIDE ( CONVERT ( CALCULATE ( [Gross Sales Value], Window ), DOUBLE ), 3 )
    )
```

**GSV Cumulative (Trend Window)**

```dax
VAR LastDay = MAX ( dim_date[date_key] )
RETURN
    CALCULATE (
        [Gross Sales Value],
        FILTER ( ALL ( dim_date ), dim_date[date_key] <= LastDay && dim_date[is_in_trend_period] = 1 )
    )
```

**GSV Same Month Last Year**

```dax
VAR CurrentInTrend = MIN ( dim_date[is_in_trend_period] )
RETURN
    IF (
        HASONEVALUE ( dim_date[year_month] ) && CurrentInTrend = 1,
        CALCULATE ( [Gross Sales Value], SAMEPERIODLASTYEAR ( dim_date[date_key] ), dim_date[is_in_trend_period] = 1 )
    )
```

**GSV YoY Growth**

```dax
VAR PreviousValue = [GSV Same Month Last Year]
RETURN IF ( NOT ISBLANK ( PreviousValue ), DIVIDE ( [Gross Sales Value] - PreviousValue, PreviousValue ) )
```

**GSV Jan-Aug 2017**

```dax
CALCULATE ( [Gross Sales Value], REMOVEFILTERS ( dim_date ), dim_date[year] = 2017, dim_date[month] <= 8 )
```

**GSV Jan-Aug 2018**

```dax
CALCULATE ( [Gross Sales Value], REMOVEFILTERS ( dim_date ), dim_date[year] = 2018, dim_date[month] <= 8 )
```

**GSV YoY Growth Jan-Aug**

```dax
DIVIDE ( [GSV Jan-Aug 2018] - [GSV Jan-Aug 2017], [GSV Jan-Aug 2017] )
```

**Orders YoY Growth Jan-Aug**

```dax
VAR Orders2017 = CALCULATE ( [Total Orders], REMOVEFILTERS ( dim_date ), dim_date[year] = 2017, dim_date[month] <= 8 )
VAR Orders2018 = CALCULATE ( [Total Orders], REMOVEFILTERS ( dim_date ), dim_date[year] = 2018, dim_date[month] <= 8 )
RETURN DIVIDE ( Orders2018 - Orders2017, Orders2017 )
```

**Delivered Orders YoY Growth Jan-Aug**

```dax
VAR Orders2017 = CALCULATE ( [Delivered Orders], REMOVEFILTERS ( dim_date ), dim_date[year] = 2017, dim_date[month] <= 8 )
VAR Orders2018 = CALCULATE ( [Delivered Orders], REMOVEFILTERS ( dim_date ), dim_date[year] = 2018, dim_date[month] <= 8 )
RETURN DIVIDE ( Orders2018 - Orders2017, Orders2017 )
```

**Selected Period Label**

```dax
VAR FirstDay = CALCULATE ( MIN ( fact_orders[purchase_date_key] ) )
VAR LastDay = CALCULATE ( MAX ( fact_orders[purchase_date_key] ) )
RETURN IF ( NOT ISBLANK ( FirstDay ), FORMAT ( FirstDay, "mmm yyyy" ) & " – " & FORMAT ( LastDay, "mmm yyyy" ) )
```

</details>

## 03 Customers

| # | Medida | Formato | Definición (población, numerador / denominador) |
|---:|---|---|---|
| 1 | `Unique Customers` | `#,0` | Personas distintas con algún pedido delivered en el contexto |
| 2 | `New Customers` | `#,0` | Personas activas en cada mes cuyo primer pedido delivered (cohort_month) es de ese mes; suma de meses |
| 3 | `Active Customers (Monthly Sum)` | `#,0` | Suma mensual de personas activas (mismo criterio que mart_monthly_kpis.active_customers) |
| 4 | `Returning Customers` | `#,0` | Personas activas del mes que ya habían comprado antes; suma de meses |
| 5 | `Returning Customers Share` | `0.00%` | Returning Customers / Active Customers (Monthly Sum) |
| 6 | `Repeat Customers (Selected Period)` | `#,0` | Personas con 2 o más pedidos delivered DENTRO del contexto seleccionado (D3, medida dinámica) |
| 7 | `Repeat Customer Rate (Selected Period)` | `0.00%` | Repeat Customers (Selected Period) / Unique Customers (D3, responde a fecha y estado) |
| 8 | `Historical Customers with Delivered Orders` | `#,0` | Histórico: personas con algún pedido delivered (93.358). Ignora todos los filtros |
| 9 | `Historical Repeat Customers` | `#,0` | Histórico: personas recurrentes (2.801). Ignora todos los filtros |
| 10 | `Historical Repeat Customer Rate` | `0.00%` | Histórico: 2.801 / 93.358 = 3,00 % (D3). Ignora todos los filtros |
| 11 | `Historical Same-Day Repeat Customers` | `#,0` | Histórico: recurrentes con la 2.ª compra el mismo día natural (829) |
| 12 | `Historical Other-Day Repeat Customers` | `#,0` | Histórico: recurrentes con la 2.ª compra en otro día natural (1.972) |
| 13 | `Historical Same-Day Repeat Share` | `0.00%` | Histórico: same-day / recurrentes (29,60 %) |
| 14 | `Historical Median Days to Second Purchase` | `#,0` | Histórico: mediana de días naturales hasta la 2.ª compra (29) |
| 15 | `GSV per Customer` | `"R$ "#,0.00` | Gross Sales Value / Unique Customers |
| 16 | `Cohort Customers` | `#,0` | Personas de las cohortes del contexto (mart_cohort_retention, periodo completo) |
| 17 | `Cohort Retention` | `0.00%` | Personas activas / personas de la cohorte (ponderada por personas, como q2_4b) |

<details><summary>Expresiones DAX</summary>

**Unique Customers**

```dax
CALCULATE ( DISTINCTCOUNT ( fact_orders[customer_unique_id] ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) )
```

**New Customers**

```dax
SUMX (
    VALUES ( dim_date[year_month] ),
    VAR CurrentMonth = dim_date[year_month]
    RETURN
        CALCULATE (
            DISTINCTCOUNT ( fact_orders[customer_unique_id] ),
            KEEPFILTERS ( fact_orders[order_status] = "delivered" ),
            dim_customer_person[cohort_month] = CurrentMonth
        )
)
```

**Active Customers (Monthly Sum)**

```dax
SUMX ( VALUES ( dim_date[year_month] ), CALCULATE ( [Unique Customers] ) )
```

**Returning Customers**

```dax
[Active Customers (Monthly Sum)] - [New Customers]
```

**Returning Customers Share**

```dax
DIVIDE ( [Returning Customers], [Active Customers (Monthly Sum)] )
```

**Repeat Customers (Selected Period)**

```dax
VAR CustomersInContext =
    CALCULATETABLE ( VALUES ( fact_orders[customer_unique_id] ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) )
RETURN
    COUNTROWS (
        FILTER (
            CustomersInContext,
            CALCULATE ( COUNTROWS ( fact_orders ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) ) >= 2
        )
    )
```

**Repeat Customer Rate (Selected Period)**

```dax
DIVIDE ( [Repeat Customers (Selected Period)], [Unique Customers] )
```

**Historical Customers with Delivered Orders**

```dax
CALCULATE ( COUNTROWS ( dim_customer_person ), REMOVEFILTERS (), dim_customer_person[has_delivered_order] = 1 )
```

**Historical Repeat Customers**

```dax
CALCULATE ( COUNTROWS ( dim_customer_person ), REMOVEFILTERS (), dim_customer_person[is_repeat_customer] = 1 )
```

**Historical Repeat Customer Rate**

```dax
DIVIDE ( [Historical Repeat Customers], [Historical Customers with Delivered Orders] )
```

**Historical Same-Day Repeat Customers**

```dax
CALCULATE ( COUNTROWS ( dim_customer_person ), REMOVEFILTERS (), dim_customer_person[is_same_day_repeat] = 1 )
```

**Historical Other-Day Repeat Customers**

```dax
CALCULATE ( COUNTROWS ( dim_customer_person ), REMOVEFILTERS (), dim_customer_person[is_other_day_repeat] = 1 )
```

**Historical Same-Day Repeat Share**

```dax
DIVIDE ( [Historical Same-Day Repeat Customers], [Historical Repeat Customers] )
```

**Historical Median Days to Second Purchase**

```dax
CALCULATE ( MEDIAN ( dim_customer_person[days_to_second_purchase] ), REMOVEFILTERS () )
```

**GSV per Customer**

```dax
DIVIDE ( CONVERT ( [Gross Sales Value], DOUBLE ), [Unique Customers] )
```

**Cohort Customers**

```dax
SUM ( mart_cohort_retention[cohort_size] )
```

**Cohort Retention**

```dax
DIVIDE ( SUM ( mart_cohort_retention[active_customers] ), SUM ( mart_cohort_retention[cohort_size] ) )
```

</details>

## 04 Products & Sellers

| # | Medida | Formato | Definición (población, numerador / denominador) |
|---:|---|---|---|
| 1 | `Category Revenue Rank` | `0` | RANK por Product Revenue al céntimo entre las categorías seleccionadas (empates compartidos) |
| 2 | `Category Revenue Share` | `0.00%` | Product Revenue de la categoría / de las categorías seleccionadas |
| 3 | `Category Cumulative Revenue Share` | `0.00%` | Pareto: cuota acumulada de las categorías con importe al céntimo >= el actual (empates comparten acumulado) |
| 4 | `Items Sold Share` | `0.00%` | Items Sold de la categoría / de las categorías seleccionadas |
| 5 | `Category Cumulative Revenue Share (All Categories)` | `0.00%` | Pareto con Top N (entrega 2): cuota acumulada sobre TODAS las categorías del contexto de fecha y estado; ignora los filtros de categoría (Top N del visual y segmentador Category); empates comparten acumulado |
| 6 | `Items Sold Share (All Categories)` | `0.00%` | Items Sold de la categoría / de TODAS las categorías del contexto de fecha y estado (entrega 2; ignora los filtros de categoría) |
| 7 | `Sellers with Sales` | `#,0` | Vendedores con artículos de pedidos delivered en el contexto (2.970 en el histórico) |
| 8 | `Top 10% Sellers Revenue Share` | `0.00%` | Cuota del Product Revenue del 10 % de vendedores con más ingresos: ceil(n × 0,10) vendedores |
| 9 | `Top 20% Sellers Revenue Share` | `0.00%` | Cuota del Product Revenue del 20 % de vendedores con más ingresos: ceil(n × 0,20) vendedores |
| 10 | `Sellers to Reach 80% Revenue` | `#,0` | Vendedores necesarios para el 80 % del Product Revenue, contando el grupo de empate completo (como q4_2) |
| 11 | `Sellers to Reach 80% Revenue Share` | `0.00%` | Sellers to Reach 80% Revenue / Sellers with Sales |
| 12 | `Seller Revenue Rank` | `0` | RANK por Product Revenue al céntimo entre los vendedores seleccionados con ventas |
| 13 | `Historical Seller Revenue Rank` | `0` | Histórico (entrega 2): puesto por Product Revenue al céntimo entre los 2.970 vendedores con ventas entregadas, periodo completo. Ignora todos los filtros; empates comparten puesto (RANK, sin desempatar por seller_id) |
| 14 | `Seller Deliveries (G', Single Seller)` | `#,0` | Pedidos de G' con un único vendedor del vendedor en contexto (denominador de su tasa de retraso) |
| 15 | `Seller Late Deliveries (G', Single Seller)` | `#,0` | Entregas tardías de esos pedidos (numerador) |
| 16 | `Seller Delay Rate` | `0.00%` | Tasa de retraso del vendedor (G', un único vendedor) |
| 17 | `Seller Delay Rate (Eligible Sellers)` | `0.00%` | Tasa de retraso solo de los vendedores con 50+ pedidos de G' con un único vendedor (entrega 2); en blanco para el resto. Permite un Top N que elige solo entre vendedores elegibles |
| 18 | `Seller Delay Rate CI Low` | `0.00%` | Límite inferior de Wilson al 95 % de la tasa de retraso del vendedor |
| 19 | `Seller Delay Rate CI High` | `0.00%` | Límite superior de Wilson al 95 % de la tasa de retraso del vendedor |
| 20 | `Seller Reviews (Single Seller)` | `#,0` | Valoraciones más recientes de pedidos delivered con un único vendedor (denominador de su nota) |
| 21 | `Seller Avg Review Score` | `0.00` | Nota media del vendedor (última valoración, pedidos delivered con un único vendedor) |
| 22 | `Seller Median Delivery Days (E)` | `0.0` | Mediana del plazo de entrega del vendedor (E, un único vendedor) |
| 23 | `Seller Meets Punctuality Threshold` | `0` | 1 si el vendedor tiene al menos 50 pedidos en el denominador de su tasa de retraso (umbral aprobado) |
| 24 | `Seller Meets Satisfaction Threshold` | `0` | 1 si el vendedor tiene al menos 50 valoraciones en el denominador de su nota media (umbral aprobado) |

<details><summary>Expresiones DAX</summary>

**Category Revenue Rank**

```dax
IF (
    HASONEVALUE ( dim_product[category_label] ) && NOT ISBLANK ( [Product Revenue] ),
    RANKX ( ALLSELECTED ( dim_product[category_label] ), ROUND ( [Product Revenue], 2 ), , DESC, SKIP )
)
```

**Category Revenue Share**

```dax
DIVIDE ( [Product Revenue], CALCULATE ( [Product Revenue], ALLSELECTED ( dim_product[category_label] ) ) )
```

**Category Cumulative Revenue Share**

```dax
VAR CurrentRevenue = ROUND ( [Product Revenue], 2 )
VAR Categories = ADDCOLUMNS ( ALLSELECTED ( dim_product[category_label] ), "@Revenue", [Product Revenue] )
RETURN
    IF (
        HASONEVALUE ( dim_product[category_label] ) && NOT ISBLANK ( CurrentRevenue ),
        DIVIDE (
            SUMX ( FILTER ( Categories, ROUND ( [@Revenue], 2 ) >= CurrentRevenue ), [@Revenue] ),
            SUMX ( Categories, [@Revenue] )
        )
    )
```

**Items Sold Share**

```dax
DIVIDE ( [Items Sold], CALCULATE ( [Items Sold], ALLSELECTED ( dim_product[category_label] ) ) )
```

**Category Cumulative Revenue Share (All Categories)**

```dax
VAR CurrentRevenue = ROUND ( [Product Revenue], 2 )
VAR Categories =
    CALCULATETABLE (
        ADDCOLUMNS ( VALUES ( dim_product[category_label] ), "@Revenue", [Product Revenue] ),
        REMOVEFILTERS ( dim_product[category_label] )
    )
RETURN
    IF (
        HASONEVALUE ( dim_product[category_label] ) && NOT ISBLANK ( CurrentRevenue ),
        DIVIDE (
            SUMX ( FILTER ( Categories, ROUND ( [@Revenue], 2 ) >= CurrentRevenue ), [@Revenue] ),
            SUMX ( Categories, [@Revenue] )
        )
    )
```

**Items Sold Share (All Categories)**

```dax
DIVIDE ( [Items Sold], CALCULATE ( [Items Sold], REMOVEFILTERS ( dim_product[category_label] ) ) )
```

**Sellers with Sales**

```dax
CALCULATE ( DISTINCTCOUNT ( fact_order_items[seller_id] ), KEEPFILTERS ( fact_orders[order_status] = "delivered" ) )
```

**Top 10% Sellers Revenue Share**

```dax
VAR SellerRevenue =
    FILTER ( ADDCOLUMNS ( VALUES ( dim_seller[seller_id] ), "@Revenue", [Product Revenue] ), NOT ISBLANK ( [@Revenue] ) )
VAR TopSellerCount = ROUNDUP ( COUNTROWS ( SellerRevenue ) * 0.10, 0 )
VAR TopSellers = TOPN ( TopSellerCount, SellerRevenue, ROUND ( [@Revenue], 2 ), DESC )
RETURN DIVIDE ( SUMX ( TopSellers, [@Revenue] ), SUMX ( SellerRevenue, [@Revenue] ) )
```

**Top 20% Sellers Revenue Share**

```dax
VAR SellerRevenue =
    FILTER ( ADDCOLUMNS ( VALUES ( dim_seller[seller_id] ), "@Revenue", [Product Revenue] ), NOT ISBLANK ( [@Revenue] ) )
VAR TopSellerCount = ROUNDUP ( COUNTROWS ( SellerRevenue ) * 0.20, 0 )
VAR TopSellers = TOPN ( TopSellerCount, SellerRevenue, ROUND ( [@Revenue], 2 ), DESC )
RETURN DIVIDE ( SUMX ( TopSellers, [@Revenue] ), SUMX ( SellerRevenue, [@Revenue] ) )
```

**Sellers to Reach 80% Revenue**

```dax
VAR SellerRevenue =
    ADDCOLUMNS (
        FILTER ( ADDCOLUMNS ( VALUES ( dim_seller[seller_id] ), "@Revenue", [Product Revenue] ), NOT ISBLANK ( [@Revenue] ) ),
        "@Rounded", ROUND ( [@Revenue], 2 )
    )
VAR TotalRevenue = SUMX ( SellerRevenue, [@Revenue] )
VAR WithCumulative =
    ADDCOLUMNS (
        SellerRevenue,
        "@Cumulative",
            VAR CurrentRevenue = [@Rounded]
            RETURN DIVIDE ( SUMX ( FILTER ( SellerRevenue, [@Rounded] >= CurrentRevenue ), [@Revenue] ), TotalRevenue )
    )
VAR Threshold = MAXX ( FILTER ( WithCumulative, [@Cumulative] >= 0.80 ), [@Rounded] )
RETURN COUNTROWS ( FILTER ( SellerRevenue, [@Rounded] >= Threshold ) )
```

**Sellers to Reach 80% Revenue Share**

```dax
DIVIDE ( [Sellers to Reach 80% Revenue], [Sellers with Sales] )
```

**Seller Revenue Rank**

```dax
IF (
    HASONEVALUE ( dim_seller[seller_id] ) && NOT ISBLANK ( [Product Revenue] ),
    RANKX (
        FILTER ( ALLSELECTED ( dim_seller[seller_id] ), NOT ISBLANK ( [Product Revenue] ) ),
        ROUND ( [Product Revenue], 2 ), , DESC, SKIP
    )
)
```

**Historical Seller Revenue Rank**

```dax
VAR CurrentSeller = SELECTEDVALUE ( dim_seller[seller_id] )
VAR AllSellers =
    CALCULATETABLE (
        ADDCOLUMNS ( VALUES ( dim_seller[seller_id] ), "@Revenue", ROUND ( [Product Revenue], 2 ) ),
        REMOVEFILTERS ()
    )
VAR CurrentRevenue = MAXX ( FILTER ( AllSellers, dim_seller[seller_id] = CurrentSeller ), [@Revenue] )
RETURN
    IF (
        NOT ISBLANK ( CurrentSeller ) && NOT ISBLANK ( CurrentRevenue ),
        COUNTROWS ( FILTER ( AllSellers, [@Revenue] > CurrentRevenue ) ) + 1
    )
```

**Seller Deliveries (G', Single Seller)**

```dax
CALCULATE (
    COUNTROWS ( fact_orders ),
    TREATAS ( VALUES ( fact_order_items[order_id] ), fact_orders[order_id] ),
    KEEPFILTERS ( fact_orders[is_single_seller] = 1 ),
    KEEPFILTERS ( fact_orders[in_population_g_prime] = 1 )
)
```

**Seller Late Deliveries (G', Single Seller)**

```dax
CALCULATE (
    SUM ( fact_orders[is_late_delivery] ),
    TREATAS ( VALUES ( fact_order_items[order_id] ), fact_orders[order_id] ),
    KEEPFILTERS ( fact_orders[is_single_seller] = 1 ),
    KEEPFILTERS ( fact_orders[in_population_g_prime] = 1 )
)
```

**Seller Delay Rate**

```dax
DIVIDE ( [Seller Late Deliveries (G', Single Seller)], [Seller Deliveries (G', Single Seller)] )
```

**Seller Delay Rate (Eligible Sellers)**

```dax
IF ( [Seller Meets Punctuality Threshold] = 1, [Seller Delay Rate] )
```

**Seller Delay Rate CI Low**

```dax
VAR N = [Seller Deliveries (G', Single Seller)]
VAR P = DIVIDE ( [Seller Late Deliveries (G', Single Seller)], N )
VAR Z = 1.96
VAR Denominator = 1 + Z ^ 2 / N
VAR Centre = ( P + Z ^ 2 / ( 2 * N ) ) / Denominator
VAR HalfWidth = Z * SQRT ( P * ( 1 - P ) / N + Z ^ 2 / ( 4 * N ^ 2 ) ) / Denominator
RETURN IF ( N > 0, Centre - HalfWidth )
```

**Seller Delay Rate CI High**

```dax
VAR N = [Seller Deliveries (G', Single Seller)]
VAR P = DIVIDE ( [Seller Late Deliveries (G', Single Seller)], N )
VAR Z = 1.96
VAR Denominator = 1 + Z ^ 2 / N
VAR Centre = ( P + Z ^ 2 / ( 2 * N ) ) / Denominator
VAR HalfWidth = Z * SQRT ( P * ( 1 - P ) / N + Z ^ 2 / ( 4 * N ^ 2 ) ) / Denominator
RETURN IF ( N > 0, Centre + HalfWidth )
```

**Seller Reviews (Single Seller)**

```dax
CALCULATE (
    COUNTROWS ( fact_reviews ),
    KEEPFILTERS ( fact_reviews[is_latest_review] = 1 ),
    TREATAS ( VALUES ( fact_order_items[order_id] ), fact_orders[order_id] ),
    KEEPFILTERS ( fact_orders[is_single_seller] = 1 ),
    KEEPFILTERS ( fact_orders[order_status] = "delivered" )
)
```

**Seller Avg Review Score**

```dax
CALCULATE (
    AVERAGE ( fact_reviews[review_score] ),
    KEEPFILTERS ( fact_reviews[is_latest_review] = 1 ),
    TREATAS ( VALUES ( fact_order_items[order_id] ), fact_orders[order_id] ),
    KEEPFILTERS ( fact_orders[is_single_seller] = 1 ),
    KEEPFILTERS ( fact_orders[order_status] = "delivered" )
)
```

**Seller Median Delivery Days (E)**

```dax
CALCULATE (
    MEDIAN ( fact_orders[delivery_time_days] ),
    TREATAS ( VALUES ( fact_order_items[order_id] ), fact_orders[order_id] ),
    KEEPFILTERS ( fact_orders[is_single_seller] = 1 ),
    KEEPFILTERS ( fact_orders[in_population_e] = 1 )
)
```

**Seller Meets Punctuality Threshold**

```dax
IF ( [Seller Deliveries (G', Single Seller)] >= 50, 1, 0 )
```

**Seller Meets Satisfaction Threshold**

```dax
IF ( [Seller Reviews (Single Seller)] >= 50, 1, 0 )
```

</details>

## 05 Logistics

| # | Medida | Formato | Definición (población, numerador / denominador) |
|---:|---|---|---|
| 1 | `Deliveries (G')` | `#,0` | Pedidos de G' (denominador de la puntualidad) |
| 2 | `Late Deliveries (G')` | `#,0` | Entregas tardías de G' (numerador) |
| 3 | `On-Time Deliveries (G')` | `#,0` | Entregas puntuales de G' |
| 4 | `Delay Rate` | `0.00%` | Delay Rate = tardías / entregas de G' (6,78 % en el histórico) |
| 5 | `Delay Rate CI Low` | `0.00%` | Límite inferior de Wilson al 95 % de la Delay Rate (6,62 % en el histórico) |
| 6 | `Delay Rate CI High` | `0.00%` | Límite superior de Wilson al 95 % de la Delay Rate (6,94 % en el histórico) |
| 7 | `On-Time Delivery Rate` | `0.00%` | On-Time Delivery Rate = puntuales / entregas de G' (93,22 % en el histórico) |
| 8 | `On-Time Delivery Rate CI Low` | `0.00%` | Límite inferior de Wilson de la puntualidad = 1 − límite superior de la Delay Rate (93,06 %) |
| 9 | `On-Time Delivery Rate CI High` | `0.00%` | Límite superior de Wilson de la puntualidad = 1 − límite inferior de la Delay Rate (93,38 %) |
| 10 | `Delay Rate (G Sensitivity)` | `0.00%` | Sensibilidad: tardías / entregas de G (6,85 % en el histórico) |
| 11 | `Orders (E)` | `#,0` | Pedidos de E (base de las duraciones) |
| 12 | `Median Delivery Time (E)` | `0.0` | Mediana de delivery_time_days en E (10 días en el histórico) |
| 13 | `Avg Delivery Time (E)` | `0.00` | Media de delivery_time_days en E (12,32 días en el histórico) |
| 14 | `Median Estimated Delivery Time (E)` | `0.0` | Mediana del plazo prometido en E (24 días en el histórico) |
| 15 | `Avg Estimated Delivery Time (E)` | `0.00` | Media del plazo prometido en E |
| 16 | `Delivered Orders (Single Seller)` | `#,0` | Pedidos delivered con un único vendedor (base del flete por ruta y ámbito: 95.203) |
| 17 | `Avg Order Freight (Single Seller)` | `"R$ "#,0.00` | Freight Revenue / pedidos delivered con un único vendedor (26,55 entre estados, 15,19 mismo estado) |
| 18 | `Deliveries (G', Single Seller)` | `#,0` | Pedidos de G' con un único vendedor (denominador por ámbito y distancia: 95.132) |
| 19 | `Late Deliveries (G', Single Seller)` | `#,0` | Entregas tardías de G' con un único vendedor (6.520) |
| 20 | `Delay Rate (Single Seller)` | `0.00%` | Delay Rate de G' con un único vendedor (por shipping_scope o distance_band) |
| 21 | `Deliveries without Distance (G', Single Seller)` | `#,0` | Pedidos de G' con un único vendedor y sin distancia (471: sin las 4 coordenadas; fuera de los tramos) |

<details><summary>Expresiones DAX</summary>

**Deliveries (G')**

```dax
CALCULATE ( COUNTROWS ( fact_orders ), KEEPFILTERS ( fact_orders[in_population_g_prime] = 1 ) )
```

**Late Deliveries (G')**

```dax
CALCULATE ( SUM ( fact_orders[is_late_delivery] ), KEEPFILTERS ( fact_orders[in_population_g_prime] = 1 ) )
```

**On-Time Deliveries (G')**

```dax
[Deliveries (G')] - [Late Deliveries (G')]
```

**Delay Rate**

```dax
DIVIDE ( [Late Deliveries (G')], [Deliveries (G')] )
```

**Delay Rate CI Low**

```dax
VAR N = [Deliveries (G')]
VAR P = DIVIDE ( [Late Deliveries (G')], N )
VAR Z = 1.96
VAR Denominator = 1 + Z ^ 2 / N
VAR Centre = ( P + Z ^ 2 / ( 2 * N ) ) / Denominator
VAR HalfWidth = Z * SQRT ( P * ( 1 - P ) / N + Z ^ 2 / ( 4 * N ^ 2 ) ) / Denominator
RETURN IF ( N > 0, Centre - HalfWidth )
```

**Delay Rate CI High**

```dax
VAR N = [Deliveries (G')]
VAR P = DIVIDE ( [Late Deliveries (G')], N )
VAR Z = 1.96
VAR Denominator = 1 + Z ^ 2 / N
VAR Centre = ( P + Z ^ 2 / ( 2 * N ) ) / Denominator
VAR HalfWidth = Z * SQRT ( P * ( 1 - P ) / N + Z ^ 2 / ( 4 * N ^ 2 ) ) / Denominator
RETURN IF ( N > 0, Centre + HalfWidth )
```

**On-Time Delivery Rate**

```dax
DIVIDE ( [On-Time Deliveries (G')], [Deliveries (G')] )
```

**On-Time Delivery Rate CI Low**

```dax
VAR Upper = [Delay Rate CI High]
RETURN IF ( NOT ISBLANK ( Upper ), 1 - Upper )
```

**On-Time Delivery Rate CI High**

```dax
VAR Lower = [Delay Rate CI Low]
RETURN IF ( NOT ISBLANK ( Lower ), 1 - Lower )
```

**Delay Rate (G Sensitivity)**

```dax
DIVIDE (
    CALCULATE ( SUM ( fact_orders[is_late_delivery] ), KEEPFILTERS ( fact_orders[in_population_g] = 1 ) ),
    CALCULATE ( COUNTROWS ( fact_orders ), KEEPFILTERS ( fact_orders[in_population_g] = 1 ) )
)
```

**Orders (E)**

```dax
CALCULATE ( COUNTROWS ( fact_orders ), KEEPFILTERS ( fact_orders[in_population_e] = 1 ) )
```

**Median Delivery Time (E)**

```dax
CALCULATE ( MEDIAN ( fact_orders[delivery_time_days] ), KEEPFILTERS ( fact_orders[in_population_e] = 1 ) )
```

**Avg Delivery Time (E)**

```dax
CALCULATE ( AVERAGE ( fact_orders[delivery_time_days] ), KEEPFILTERS ( fact_orders[in_population_e] = 1 ) )
```

**Median Estimated Delivery Time (E)**

```dax
CALCULATE ( MEDIAN ( fact_orders[estimated_delivery_time_days] ), KEEPFILTERS ( fact_orders[in_population_e] = 1 ) )
```

**Avg Estimated Delivery Time (E)**

```dax
CALCULATE ( AVERAGE ( fact_orders[estimated_delivery_time_days] ), KEEPFILTERS ( fact_orders[in_population_e] = 1 ) )
```

**Delivered Orders (Single Seller)**

```dax
CALCULATE (
    COUNTROWS ( fact_orders ),
    KEEPFILTERS ( fact_orders[order_status] = "delivered" ),
    KEEPFILTERS ( fact_orders[is_single_seller] = 1 )
)
```

**Avg Order Freight (Single Seller)**

```dax
DIVIDE (
    CONVERT ( CALCULATE ( [Freight Revenue], KEEPFILTERS ( fact_orders[is_single_seller] = 1 ) ), DOUBLE ),
    [Delivered Orders (Single Seller)]
)
```

**Deliveries (G', Single Seller)**

```dax
CALCULATE ( [Deliveries (G')], KEEPFILTERS ( fact_orders[is_single_seller] = 1 ) )
```

**Late Deliveries (G', Single Seller)**

```dax
CALCULATE ( [Late Deliveries (G')], KEEPFILTERS ( fact_orders[is_single_seller] = 1 ) )
```

**Delay Rate (Single Seller)**

```dax
DIVIDE ( [Late Deliveries (G', Single Seller)], [Deliveries (G', Single Seller)] )
```

**Deliveries without Distance (G', Single Seller)**

```dax
CALCULATE ( [Deliveries (G', Single Seller)], KEEPFILTERS ( ISBLANK ( fact_orders[distance_km] ) ) )
```

</details>

## 06 Payments

| # | Medida | Formato | Definición (población, numerador / denominador) |
|---:|---|---|---|
| 1 | `Payment Records` | `#,0` | Registros de pago |
| 2 | `Payment Value` | `"R$ "#,0.00` | Suma de payment_value (no es una métrica de ventas) |
| 3 | `Orders with Payments` | `#,0` | Pedidos con algún registro del método en contexto (un pedido con dos métodos cuenta en ambos) |
| 4 | `Payment Value Share` | `0.00%` | Payment Value del método / de los métodos seleccionados |
| 5 | `Orders Using Method Share` | `0.00%` | Pedidos que usan el método / pedidos con algún pago |
| 6 | `Card Payments (Valid Installments)` | `#,0` | Registros con tarjeta de crédito y cuotas válidas (base del análisis de cuotas: 76.793) |
| 7 | `Installment Payments` | `#,0` | Pagos con tarjeta a plazos (más de 1 cuota) |
| 8 | `Installment Rate` | `0.00%` | Installment Payments / Card Payments (Valid Installments) (66,85 % en el histórico) |
| 9 | `Avg Installments` | `0.00` | Media de cuotas de los pagos con tarjeta válidos (3,51) |
| 10 | `Card Payments Share` | `0.00%` | Distribución de cuotas: pagos del grupo / pagos con tarjeta válidos seleccionados |

<details><summary>Expresiones DAX</summary>

**Payment Records**

```dax
COUNTROWS ( fact_payments )
```

**Payment Value**

```dax
SUM ( fact_payments[payment_value] )
```

**Orders with Payments**

```dax
DISTINCTCOUNT ( fact_payments[order_id] )
```

**Payment Value Share**

```dax
DIVIDE ( [Payment Value], CALCULATE ( [Payment Value], ALLSELECTED ( fact_payments[payment_type] ) ) )
```

**Orders Using Method Share**

```dax
DIVIDE ( [Orders with Payments], CALCULATE ( [Orders with Payments], ALLSELECTED ( fact_payments[payment_type] ) ) )
```

**Card Payments (Valid Installments)**

```dax
CALCULATE (
    COUNTROWS ( fact_payments ),
    KEEPFILTERS ( fact_payments[payment_type] = "credit_card" ),
    KEEPFILTERS ( fact_payments[has_invalid_installments] = 0 )
)
```

**Installment Payments**

```dax
CALCULATE ( [Card Payments (Valid Installments)], KEEPFILTERS ( fact_payments[payment_installments] > 1 ) )
```

**Installment Rate**

```dax
DIVIDE ( [Installment Payments], [Card Payments (Valid Installments)] )
```

**Avg Installments**

```dax
CALCULATE (
    AVERAGE ( fact_payments[payment_installments] ),
    KEEPFILTERS ( fact_payments[payment_type] = "credit_card" ),
    KEEPFILTERS ( fact_payments[has_invalid_installments] = 0 )
)
```

**Card Payments Share**

```dax
DIVIDE (
    [Card Payments (Valid Installments)],
    CALCULATE ( [Card Payments (Valid Installments)], ALLSELECTED ( fact_payments[installments_group] ) )
)
```

</details>

## 07 Satisfaction

| # | Medida | Formato | Definición (población, numerador / denominador) |
|---:|---|---|---|
| 1 | `Reviews (Latest)` | `#,0` | Valoraciones más recientes (98.673 en el histórico) |
| 2 | `Avg Review Score` | `0.00` | Nota media de la última valoración (4,09 en el histórico) |
| 3 | `Median Review Score` | `0.0` | Mediana de la última valoración |
| 4 | `1-Star Review Share` | `0.00%` | Valoraciones de 1 estrella / valoraciones |
| 5 | `5-Star Review Share` | `0.00%` | Valoraciones de 5 estrellas / valoraciones |
| 6 | `Review Share` | `0.00%` | Valoraciones de la nota / valoraciones seleccionadas (distribución) |

<details><summary>Expresiones DAX</summary>

**Reviews (Latest)**

```dax
CALCULATE ( COUNTROWS ( fact_reviews ), KEEPFILTERS ( fact_reviews[is_latest_review] = 1 ) )
```

**Avg Review Score**

```dax
CALCULATE ( AVERAGE ( fact_reviews[review_score] ), KEEPFILTERS ( fact_reviews[is_latest_review] = 1 ) )
```

**Median Review Score**

```dax
CALCULATE ( MEDIAN ( fact_reviews[review_score] ), KEEPFILTERS ( fact_reviews[is_latest_review] = 1 ) )
```

**1-Star Review Share**

```dax
DIVIDE ( CALCULATE ( [Reviews (Latest)], KEEPFILTERS ( fact_reviews[review_score] = 1 ) ), [Reviews (Latest)] )
```

**5-Star Review Share**

```dax
DIVIDE ( CALCULATE ( [Reviews (Latest)], KEEPFILTERS ( fact_reviews[review_score] = 5 ) ), [Reviews (Latest)] )
```

**Review Share**

```dax
DIVIDE ( [Reviews (Latest)], CALCULATE ( [Reviews (Latest)], ALLSELECTED ( fact_reviews[review_score] ) ) )
```

</details>

## 99 Display Labels

| # | Medida | Formato | Definición (población, numerador / denominador) |
|---:|---|---|---|
| 1 | `Label Purchase Date` | `texto` | Subtítulo de cabecera: "Purchase date: Jan 2017 – Aug 2018" (usa Selected Period Label) |
| 2 | `Label On-Time Delivery Rate CI` | `texto` | Subtítulo: "95% CI [low; high]" de la On-Time Delivery Rate (límites de Wilson ya validados) |
| 3 | `Label Delay Rate CI` | `texto` | Subtítulo: "95% CI [low; high]" de la Delay Rate (límites de Wilson ya validados) |
| 4 | `Label Sellers to Reach 80%` | `texto` | Subtítulo: "N sellers reach 80% of revenue" (usa Sellers to Reach 80% Revenue) |
| 5 | `Label Orders without Distance` | `texto` | Nota: "Orders without distance: N" (usa Deliveries without Distance (G', Single Seller)) |
| 6 | `Label Purchase Period` | `texto` | Subtítulo de cabecera: "Purchase date: Nov 2017" si el contexto es un solo mes, "Purchase date: Jan 2017 – Aug 2018" si son varios (usa Selected Period Label). Sustituye a Label Purchase Date en los visuales (revisión final de presentación) |
| 7 | `Tooltip Product Revenue` | `texto` | Tooltip de tarjeta KPI: [Product Revenue] con su formato ("R$ "#,0.00) fijado en en-US |
| 8 | `Tooltip Freight Revenue` | `texto` | Tooltip de tarjeta KPI: [Freight Revenue] con su formato ("R$ "#,0.00) fijado en en-US |
| 9 | `Tooltip Total Orders` | `texto` | Tooltip de tarjeta KPI: [Total Orders] con su formato (#,0) fijado en en-US |
| 10 | `Tooltip Delivered Orders Share` | `texto` | Tooltip de tarjeta KPI: [Delivered Orders Share] con su formato (0.00%) fijado en en-US |
| 11 | `Tooltip Product AOV` | `texto` | Tooltip de tarjeta KPI: [Product AOV] con su formato ("R$ "#,0.00) fijado en en-US |
| 12 | `Tooltip On-Time Deliveries (G')` | `texto` | Tooltip de tarjeta KPI: [On-Time Deliveries (G')] con su formato (#,0) fijado en en-US |
| 13 | `Tooltip Deliveries (G')` | `texto` | Tooltip de tarjeta KPI: [Deliveries (G')] con su formato (#,0) fijado en en-US |
| 14 | `Tooltip Reviews (Latest)` | `texto` | Tooltip de tarjeta KPI: [Reviews (Latest)] con su formato (#,0) fijado en en-US |
| 15 | `Tooltip Delivered Orders` | `texto` | Tooltip de tarjeta KPI: [Delivered Orders] con su formato (#,0) fijado en en-US |
| 16 | `Tooltip Active Customers (Monthly Sum)` | `texto` | Tooltip de tarjeta KPI: [Active Customers (Monthly Sum)] con su formato (#,0) fijado en en-US |
| 17 | `Tooltip Repeat Customers (Selected Period)` | `texto` | Tooltip de tarjeta KPI: [Repeat Customers (Selected Period)] con su formato (#,0) fijado en en-US |
| 18 | `Tooltip Unique Customers` | `texto` | Tooltip de tarjeta KPI: [Unique Customers] con su formato (#,0) fijado en en-US |
| 19 | `Tooltip Historical Repeat Customers` | `texto` | Tooltip de tarjeta KPI: [Historical Repeat Customers] con su formato (#,0) fijado en en-US |
| 20 | `Tooltip Historical Customers with Delivered Orders` | `texto` | Tooltip de tarjeta KPI: [Historical Customers with Delivered Orders] con su formato (#,0) fijado en en-US |
| 21 | `Tooltip Historical Same-Day Repeat Customers` | `texto` | Tooltip de tarjeta KPI: [Historical Same-Day Repeat Customers] con su formato (#,0) fijado en en-US |
| 22 | `Tooltip Historical Other-Day Repeat Customers` | `texto` | Tooltip de tarjeta KPI: [Historical Other-Day Repeat Customers] con su formato (#,0) fijado en en-US |
| 23 | `Tooltip Sellers to Reach 80% Revenue Share` | `texto` | Tooltip de tarjeta KPI: [Sellers to Reach 80% Revenue Share] con su formato (0.00%) fijado en en-US |
| 24 | `Tooltip Top 20% Sellers Revenue Share` | `texto` | Tooltip de tarjeta KPI: [Top 20% Sellers Revenue Share] con su formato (0.00%) fijado en en-US |
| 25 | `Tooltip Late Deliveries (G')` | `texto` | Tooltip de tarjeta KPI: [Late Deliveries (G')] con su formato (#,0) fijado en en-US |
| 26 | `Tooltip Orders (E)` | `texto` | Tooltip de tarjeta KPI: [Orders (E)] con su formato (#,0) fijado en en-US |
| 27 | `Tooltip Delay Rate (G Sensitivity)` | `texto` | Tooltip de tarjeta KPI: [Delay Rate (G Sensitivity)] con su formato (0.00%) fijado en en-US |
| 28 | `Tooltip Installment Payments` | `texto` | Tooltip de tarjeta KPI: [Installment Payments] con su formato (#,0) fijado en en-US |
| 29 | `Tooltip Card Payments (Valid Installments)` | `texto` | Tooltip de tarjeta KPI: [Card Payments (Valid Installments)] con su formato (#,0) fijado en en-US |
| 30 | `Tooltip Median Review Score` | `texto` | Tooltip de tarjeta KPI: [Median Review Score] con su formato (0.0) fijado en en-US |
| 31 | `Tooltip 5-Star Review Share` | `texto` | Tooltip de tarjeta KPI: [5-Star Review Share] con su formato (0.00%) fijado en en-US |

<details><summary>Expresiones DAX</summary>

**Label Purchase Date**

```dax
VAR PeriodLabel = [Selected Period Label]
RETURN IF ( ISBLANK ( PeriodLabel ), "Purchase date: no orders in the selection", "Purchase date: " & PeriodLabel )
```

**Label On-Time Delivery Rate CI**

```dax
VAR Low = [On-Time Delivery Rate CI Low]
VAR High = [On-Time Delivery Rate CI High]
RETURN IF ( NOT ISBLANK ( Low ) && NOT ISBLANK ( High ), "95% CI [" & FORMAT ( Low, "0.00%" ) & "; " & FORMAT ( High, "0.00%" ) & "]" )
```

**Label Delay Rate CI**

```dax
VAR Low = [Delay Rate CI Low]
VAR High = [Delay Rate CI High]
RETURN IF ( NOT ISBLANK ( Low ) && NOT ISBLANK ( High ), "95% CI [" & FORMAT ( Low, "0.00%" ) & "; " & FORMAT ( High, "0.00%" ) & "]" )
```

**Label Sellers to Reach 80%**

```dax
VAR Sellers = [Sellers to Reach 80% Revenue]
RETURN IF ( NOT ISBLANK ( Sellers ), FORMAT ( Sellers, "#,0" ) & " sellers reach 80% of revenue" )
```

**Label Orders without Distance**

```dax
"Orders without distance (excluded from bands): " & FORMAT ( COALESCE ( [Deliveries without Distance (G', Single Seller)], 0 ), "#,0" )
```

**Label Purchase Period**

```dax
VAR PeriodLabel = [Selected Period Label]
VAR Separator = SEARCH ( " – ", PeriodLabel, 1, 0 )
VAR FirstMonth = IF ( Separator > 0, LEFT ( PeriodLabel, Separator - 1 ), PeriodLabel )
VAR LastMonth = IF ( Separator > 0, MID ( PeriodLabel, Separator + 3, 20 ), PeriodLabel )
RETURN
    SWITCH (
        TRUE (),
        ISBLANK ( PeriodLabel ), "Purchase date: no orders in the selection",
        FirstMonth = LastMonth, "Purchase date: " & FirstMonth,
        "Purchase date: " & PeriodLabel
    )
```

**Tooltip Product Revenue**

```dax
VAR SourceValue = [Product Revenue]
RETURN IF ( NOT ISBLANK ( SourceValue ), "R$ " & FORMAT ( SourceValue, "#,0.00", "en-US" ) )
```

**Tooltip Freight Revenue**

```dax
VAR SourceValue = [Freight Revenue]
RETURN IF ( NOT ISBLANK ( SourceValue ), "R$ " & FORMAT ( SourceValue, "#,0.00", "en-US" ) )
```

**Tooltip Total Orders**

```dax
VAR SourceValue = [Total Orders]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Delivered Orders Share**

```dax
VAR SourceValue = [Delivered Orders Share]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "0.00%", "en-US" ) )
```

**Tooltip Product AOV**

```dax
VAR SourceValue = [Product AOV]
RETURN IF ( NOT ISBLANK ( SourceValue ), "R$ " & FORMAT ( SourceValue, "#,0.00", "en-US" ) )
```

**Tooltip On-Time Deliveries (G')**

```dax
VAR SourceValue = [On-Time Deliveries (G')]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Deliveries (G')**

```dax
VAR SourceValue = [Deliveries (G')]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Reviews (Latest)**

```dax
VAR SourceValue = [Reviews (Latest)]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Delivered Orders**

```dax
VAR SourceValue = [Delivered Orders]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Active Customers (Monthly Sum)**

```dax
VAR SourceValue = [Active Customers (Monthly Sum)]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Repeat Customers (Selected Period)**

```dax
VAR SourceValue = [Repeat Customers (Selected Period)]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Unique Customers**

```dax
VAR SourceValue = [Unique Customers]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Historical Repeat Customers**

```dax
VAR SourceValue = [Historical Repeat Customers]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Historical Customers with Delivered Orders**

```dax
VAR SourceValue = [Historical Customers with Delivered Orders]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Historical Same-Day Repeat Customers**

```dax
VAR SourceValue = [Historical Same-Day Repeat Customers]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Historical Other-Day Repeat Customers**

```dax
VAR SourceValue = [Historical Other-Day Repeat Customers]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Sellers to Reach 80% Revenue Share**

```dax
VAR SourceValue = [Sellers to Reach 80% Revenue Share]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "0.00%", "en-US" ) )
```

**Tooltip Top 20% Sellers Revenue Share**

```dax
VAR SourceValue = [Top 20% Sellers Revenue Share]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "0.00%", "en-US" ) )
```

**Tooltip Late Deliveries (G')**

```dax
VAR SourceValue = [Late Deliveries (G')]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Orders (E)**

```dax
VAR SourceValue = [Orders (E)]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Delay Rate (G Sensitivity)**

```dax
VAR SourceValue = [Delay Rate (G Sensitivity)]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "0.00%", "en-US" ) )
```

**Tooltip Installment Payments**

```dax
VAR SourceValue = [Installment Payments]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Card Payments (Valid Installments)**

```dax
VAR SourceValue = [Card Payments (Valid Installments)]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "#,0", "en-US" ) )
```

**Tooltip Median Review Score**

```dax
VAR SourceValue = [Median Review Score]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "0.0", "en-US" ) )
```

**Tooltip 5-Star Review Share**

```dax
VAR SourceValue = [5-Star Review Share]
RETURN IF ( NOT ISBLANK ( SourceValue ), FORMAT ( SourceValue, "0.00%", "en-US" ) )
```

</details>
