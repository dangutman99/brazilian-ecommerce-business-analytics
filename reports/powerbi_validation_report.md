# Validación del modelo de Power BI

> Informe generado automáticamente por `powerbi/tools/open_dashboard.ps1`. No editar a mano.

| Elemento | Valor |
|---|---|
| Resultado | **TODAS LAS COMPROBACIONES SUPERADAS** |
| Fecha | 2026-12-12 18:03:45 – 18:10:11 (386 s; actualización 133 s) |
| Power BI Desktop | 2.160.1233.0 (Microsoft Store) |
| Proyecto | `powerbi/olist_dashboard.pbip` |
| Exportaciones | `data/analytics/exports` (15/15 idénticas a las validadas en la Fase 5) |

## 1. Cargas (17/17 correctas)

| Tabla | Origen | Función | Filas esperadas | Filas cargadas | Estado | ok |
|---|---|---|---:|---:|---|---|
| `dim_date` | dim_date.csv | Dimension (date table) | 800 | 800 | Ready | OK |
| `dim_customer_person` | dim_customer_person.csv | Dimension | 96,096 | 96,096 | Ready | OK |
| `dim_seller` | dim_seller.csv | Dimension | 3,095 | 3,095 | Ready | OK |
| `dim_product` | dim_product.csv | Dimension | 32,951 | 32,951 | Ready | OK |
| `fact_orders` | fact_orders.csv | Fact (order header) | 99,441 | 99,441 | Ready | OK |
| `fact_order_items` | fact_order_items.csv | Fact | 112,650 | 112,650 | Ready | OK |
| `fact_payments` | fact_payments.csv | Fact | 103,886 | 103,886 | Ready | OK |
| `fact_reviews` | fact_reviews.csv | Fact | 99,224 | 99,224 | Ready | OK |
| `mart_cohort_retention` | mart_cohort_retention.csv | Mart (full period) | 278 | 278 | Ready | OK |
| `mart_route_logistics` | mart_route_logistics.csv | Mart (full period) | 408 | 408 | Ready | OK |
| `mart_logistics_populations` | mart_logistics_populations.csv | Mart (full period) | 4 | 4 | Ready | OK |
| `mart_seller_performance` | mart_seller_performance.csv | Mart (full period) | 2,970 | 2,970 | Ready | OK |
| `mart_monthly_kpis` | mart_monthly_kpis.csv | Validation mart (hidden) | 20 | 20 | Ready | OK |
| `mart_category_performance` | mart_category_performance.csv | Validation mart (hidden) | 74 | 74 | Ready | OK |
| `mart_satisfaction_by_delivery` | mart_satisfaction_by_delivery.csv | Validation mart (hidden) | 12 | 12 | Ready | OK |
| `order_value_bands` | (no CSV) | Auxiliary (static table in Power Query) | 6 | 6 | Ready | OK |
| `_Measures` | (no CSV) | Measures table (calculated) | 1 | 1 | Ready | OK |

## 2. Estructura del modelo

| Comprobación | Resultado | ok |
|---|---|---|
| Exactly 17 tables, none unexpected (no auto date/time tables) | 17 tables; unexpected: none | OK |
| Auto date/time disabled | __PBI_TimeIntelligenceEnabled = 0 | OK |
| Model culture en-US | culture = en-US; sourceQueryCulture = en-US | OK |
| dim_date marked as date table (dataCategory Time, key date_key) | dataCategory = Time; date_key isKey = True; type = DateTime | OK |
| ExportsFolder points to the local exports | `<repositorio>\data\analytics\exports` | OK |

## 3. Relaciones (7/7 correctas)

| # | Desde (lado *) | Hacia (lado 1) | Activa | Cardinalidad | Filtro | Estado | ok |
|---|---|---|---|---|---|---|---|
| R1 | `fact_orders[purchase_date_key]` | `dim_date[date_key]` | True | Many:One | OneDirection | Ready | OK |
| R2 | `fact_orders[customer_unique_id]` | `dim_customer_person[customer_unique_id]` | True | Many:One | OneDirection | Ready | OK |
| R3 | `fact_order_items[order_id]` | `fact_orders[order_id]` | True | Many:One | OneDirection | Ready | OK |
| R4 | `fact_payments[order_id]` | `fact_orders[order_id]` | True | Many:One | OneDirection | Ready | OK |
| R5 | `fact_reviews[order_id]` | `fact_orders[order_id]` | True | Many:One | OneDirection | Ready | OK |
| R6 | `fact_order_items[product_id]` | `dim_product[product_id]` | True | Many:One | OneDirection | Ready | OK |
| R7 | `fact_order_items[seller_id]` | `dim_seller[seller_id]` | True | Many:One | OneDirection | Ready | OK |

## 4. Medidas (137/137 sin errores: 106 KPI y 31 de presentación)

| Carpeta | Medidas | Sin errores |
|---|---:|---:|
| 01 Commercial | 16 | 16 |
| 02 Trends & Growth | 12 | 12 |
| 03 Customers | 17 | 17 |
| 04 Products & Sellers | 24 | 24 |
| 05 Logistics | 21 | 21 |
| 06 Payments | 10 | 10 |
| 07 Satisfaction | 6 | 6 |
| 99 Display Labels | 31 | 31 |

## 5. Validaciones (14/14 superadas)

| Validación | Filas | Filas con ok = FALSE | Tiempo (s) | Resultado |
|---|---:|---:|---:|---|
| VAL-01 Historical totals | 51 | 0 | 12.6 | SUPERADA |
| VAL-02 Trend window | 6 | 0 | 0.2 | SUPERADA |
| VAL-03 Monthly KPIs vs mart | 1 | 0 | 2.2 | SUPERADA |
| VAL-04 Categories vs mart | 1 | 0 | 0.4 | SUPERADA |
| VAL-05 Sellers vs mart | 1 | 0 | 27.3 | SUPERADA |
| VAL-06 Punctuality by period and scope | 16 | 0 | 1.2 | SUPERADA |
| VAL-07 Distance bands | 6 | 0 | 0.6 | SUPERADA |
| VAL-08 Satisfaction groups | 1 | 0 | 0.4 | SUPERADA |
| VAL-09 Payment methods | 5 | 0 | 0.3 | SUPERADA |
| VAL-10 Installments distribution | 10 | 0 | 0.1 | SUPERADA |
| VAL-11 Cohorts, value bands and status groups | 12 | 0 | 5.3 | SUPERADA |
| INT-01 Slicers and relationship propagation | 15 | 0 | 0.3 | SUPERADA |
| INT-02 Visual-level filters and ALLSELECTED | 11 | 0 | 56.0 | SUPERADA |
| INT-03 Full-period and historical visuals ignore slicers | 7 | 0 | 0.8 | SUPERADA |

### VAL-01 Historical totals

| area | check | expected | actual | tolerance | ok |
|---|---|---|---|---|---|
| Commercial | Delivered Orders | 96478 | 96478 | 0 | True |
| Commercial | Freight Revenue | 2198275.64 | 2198275.64 | 0.005 | True |
| Commercial | Gross Sales Value | 15419773.75 | 15419773.75 | 0.005 | True |
| Commercial | Items Sold | 110197 | 110197 | 0 | True |
| Commercial | Product AOV | 137.041586 | 137.0415857501 | 0.000001 | True |
| Commercial | Product Revenue | 13221498.11 | 13221498.11 | 0.005 | True |
| Commercial | Total AOV | 159.826839 | 159.8268387612 | 0.000001 | True |
| Commercial | Total Orders | 99441 | 99441 | 0 | True |
| Customers | Historical Median Days to Second Purchase | 29 | 29 | 0 | True |
| Customers | Historical Other-Day Repeat Customers | 1972 | 1972 | 0 | True |
| Customers | Historical Repeat Customer Rate | 0.030002785 | 0.030002785 | 0.0000001 | True |
| Customers | Historical Repeat Customers | 2801 | 2801 | 0 | True |
| Customers | Historical Same-Day Repeat Customers | 829 | 829 | 0 | True |
| Customers | Repeat Customer Rate (Selected Period), sin filtros | 0.030002785 | 0.030002785 | 0.0000001 | True |
| Customers | Unique Customers | 93358 | 93358 | 0 | True |
| Logistics | Avg Delivery Time (E) | 12.323022 | 12.3230223873 | 0.000001 | True |
| Logistics | Delay Rate | 0.067779553 | 0.067779553 | 0.0000001 | True |
| Logistics | Delay Rate (G Sensitivity) | 0.0684567005 | 0.0684567005 | 0.0000001 | True |
| Logistics | Delay Rate CI High | 0.06938377 | 0.0693837709 | 0.00000001 | True |
| Logistics | Delay Rate CI Low | 0.06620979 | 0.0662097873 | 0.00000001 | True |
| Logistics | Delivered Orders (Single Seller) | 95203 | 95203 | 0 | True |
| Logistics | Deliveries (G') | 96386 | 96386 | 0 | True |
| Logistics | Deliveries (G', Single Seller) | 95132 | 95132 | 0 | True |
| Logistics | Deliveries without Distance (G', Single Seller) | 471 | 471 | 0 | True |
| Logistics | Late Deliveries (G') | 6533 | 6533 | 0 | True |
| Logistics | Late Deliveries (G', Single Seller) | 6520 | 6520 | 0 | True |
| Logistics | Median Delivery Time (E) | 10 | 10 | 0 | True |
| Logistics | Median Estimated Delivery Time (E) | 24 | 24 | 0 | True |
| Logistics | On-Time Delivery Rate | 0.932220447 | 0.932220447 | 0.0000001 | True |
| Logistics | On-Time Delivery Rate CI High | 0.93379021 | 0.9337902127 | 0.00000001 | True |
| Logistics | On-Time Delivery Rate CI Low | 0.93061623 | 0.9306162291 | 0.00000001 | True |
| Logistics | Orders (E) | 94786 | 94786 | 0 | True |
| Payments | Avg Installments | 3.507247 | 3.5072467543 | 0.000001 | True |
| Payments | Card Payments (Valid Installments) | 76793 | 76793 | 0 | True |
| Payments | Installment Payments | 51338 | 51338 | 0 | True |
| Payments | Installment Rate | 0.6685244749 | 0.6685244749 | 0.0000001 | True |
| Payments | Orders with Payments | 99440 | 99440 | 0 | True |
| Payments | Payment Records | 103886 | 103886 | 0 | True |
| Payments | Payment Value | 16008872.12 | 16008872.12 | 0.005 | True |
| Satisfaction | 1-Star Review Share | 0.11518855 | 0.1151885521 | 0.00000001 | True |
| Satisfaction | 5-Star Review Share | 0.57767576 | 0.5776757573 | 0.00000001 | True |
| Satisfaction | Avg Review Score | 4.086265 | 4.086264733 | 0.000001 | True |
| Satisfaction | Median Review Score | 5 | 5 | 0 | True |
| Satisfaction | Reviews (Latest) | 98673 | 98673 | 0 | True |
| Sellers | Sellers to Reach 80% Revenue | 533 | 533 | 0 | True |
| Sellers | Sellers with Sales | 2970 | 2970 | 0 | True |
| Sellers | Top 10% Sellers Revenue Share | 0.67110976 | 0.671109756 | 0.00000001 | True |
| Sellers | Top 20% Sellers Revenue Share | 0.82287647 | 0.822876466 | 0.00000001 | True |
| Trends | Delivered Orders YoY Growth Jan-Aug | 1.3994454 | 1.3994454041 | 0.0000001 | True |
| Trends | GSV YoY Growth Jan-Aug | 1.4335826 | 1.433582605 | 0.0000001 | True |
| Trends | Orders YoY Growth Jan-Aug | 1.35070533 | 1.3507053292 | 0.0000001 | True |

### VAL-02 Trend window

| check | expected | actual | tolerance | ok |
|---|---|---|---|---|
| Delivered Orders | 96211 | 96211 | 0 | True |
| Product Revenue | 13181027.13 | 13181027.13 | 0.005 | True |
| Freight Revenue | 2192092.88 | 2192092.88 | 0.005 | True |
| Gross Sales Value | 15373120.01 | 15373120.01 | 0.005 | True |
| Deliveries (G') | 96123 | 96123 | 0 | True |
| Selected Period Label | 1 | 1 | 0 | True |

### VAL-03 Monthly KPIs vs mart

| months_pbi | months_mart | months_with_mismatches | ok |
|---|---|---|---|
| 20 | 20 | 0 | True |

### VAL-04 Categories vs mart

| categories_pbi | categories_mart | categories_with_mismatches | ok |
|---|---|---|---|
| 74 | 74 | 0 | True |

### VAL-05 Sellers vs mart

| sellers_pbi | sellers_mart | sellers_with_mismatches | sellers_meeting_punctuality_threshold | sellers_meeting_satisfaction_threshold | ok |
|---|---|---|---|---|---|
| 2970 | 2970 | 0 | 415 | 411 | True |

### VAL-06 Punctuality by period and scope

| check | expected | actual | tolerance | ok |
|---|---|---|---|---|
| Peak months: late | 3158 | 3158 | 0 | True |
| Peak months: deliveries | 20846 | 20846 | 0 | True |
| Rest of trend window: late | 3372 | 3372 | 0 | True |
| Rest of trend window: deliveries | 75277 | 75277 | 0 | True |
| Outside trend window: late | 3 | 3 | 0 | True |
| Outside trend window: deliveries | 263 | 263 | 0 | True |
| Inter-state: late | 4961 | 4961 | 0 | True |
| Inter-state: deliveries | 60954 | 60954 | 0 | True |
| Same-state: late | 1559 | 1559 | 0 | True |
| Same-state: deliveries | 34178 | 34178 | 0 | True |
| Inter-state: delivered orders (freight base) | 60964 | 60964 | 0 | True |
| Same-state: delivered orders (freight base) | 34239 | 34239 | 0 | True |
| Inter-state: avg order freight | 26.554036 | 26.5540363165 | 0.000001 | True |
| Same-state: avg order freight | 15.18553 | 15.1855299512 | 0.000001 | True |
| SP (customer state): deliveries | 40427 | 40427 | 0 | True |
| SP (customer state): unique customers, all orders | 40302 | 40302 | 0 | True |

### VAL-07 Distance bands

| band | expected_late | expected_deliveries | expected_median_e | actual_late | actual_deliveries | actual_median_e | ok |
|---|---|---|---|---|---|---|---|
| 1 | 518 | 11602 | 5 | 518 | 11602 | 5 | True |
| 2 | 597 | 12719 | 7 | 597 | 12719 | 7 | True |
| 3 | 1934 | 29772 | 10 | 1934 | 29772 | 10 | True |
| 4 | 1830 | 25385 | 12 | 1830 | 25385 | 12 | True |
| 5 | 923 | 9610 | 15 | 923 | 9610 | 15 | True |
| 6 | 673 | 5573 | 18 | 673 | 5573 | 18 | True |

### VAL-08 Satisfaction groups

| groups_pbi | groups_mart | groups_with_mismatches | on_time_answered_after_n | on_time_answered_after_mean | late_answered_after_n | late_answered_after_mean | late_expired_before_n | late_expired_before_mean | ok |
|---|---|---|---|---|---|---|---|---|---|
| 12 | 12 | 0 | 89263 | 4.2909492175 | 1907 | 3.7205034085 | 4430 | 1.6347629797 | True |

### VAL-09 Payment methods

| payment_type | expected_records | expected_value | expected_orders | ok |
|---|---|---|---|---|
| credit_card | 76795 | 12542084.19 | 76505 | True |
| boleto | 19784 | 2869361.27 | 19784 | True |
| voucher | 5775 | 379436.87 | 3866 | True |
| debit_card | 1529 | 217989.79 | 1528 | True |
| not_defined | 3 | 0 | 3 | True |

### VAL-10 Installments distribution

| installments_group | expected_card_payments | actual_card_payments | ok |
|---|---|---|---|
| 01 | 25455 | 25455 | True |
| 02 | 12413 | 12413 | True |
| 03 | 10461 | 10461 | True |
| 04 | 7098 | 7098 | True |
| 05 | 5239 | 5239 | True |
| 06 | 3920 | 3920 | True |
| 07 | 1626 | 1626 | True |
| 08 | 4268 | 4268 | True |
| 09 | 644 | 644 | True |
| 10+ | 5669 | 5669 | True |

### VAL-11 Cohorts, value bands and status groups

| check | expected | actual | tolerance | ok |
|---|---|---|---|---|
| Cohort retention k = 1 (trend cohorts) | 0.0048303623 | 0.0048303623 | 0.0000001 | True |
| Cohort retention k = 12 (trend cohorts) | 0.0016821644 | 0.0016821644 | 0.0000001 | True |
| Cohort customers (k = 0, all cohorts) | 93358 | 93358 | 0 | True |
| Value band 0-50: orders | 16508 | 16508 | 0 | True |
| Value band 50-100: orders | 29420 | 29420 | 0 | True |
| Value band 100-200: orders | 31011 | 31011 | 0 | True |
| Value band 200-500: orders | 15465 | 15465 | 0 | True |
| Value band 500-1,000: orders | 2967 | 2967 | 0 | True |
| Value band >1,000: orders | 1107 | 1107 | 0 | True |
| Value band >1,000: GSV | 1749306.14 | 1749306.14 | 0.005 | True |
| Status group: canceled or unavailable | 1234 | 1234 | 0 | True |
| Status group: in progress or no delivery recorded | 1729 | 1729 | 0 | True |

### INT-01 Slicers and relationship propagation

| check | expected | actual | tolerance | ok |
|---|---|---|---|---|
| Analysis Period = trend window: delivered orders (VAL-02) | 96211 | 96211 | 0 | True |
| Trend visual filter keeps 20 months | 20 | 20 | 0 | True |
| Trend window starts in 2017-01 (1 = yes) | 1 | 1 | 0 | True |
| Trend window ends in 2018-08 (1 = yes) | 1 | 1 | 0 | True |
| Year-Month = 2017-11: orders equal mart_monthly_kpis | 7544 | 7544 | 0 | True |
| Customer State = SP filters payments through R4 | 5998226.96 | 5998226.96 | 0.005 | True |
| Customer State = SP filters latest reviews through R5 | 41472 | 41472 | 0 | True |
| Category filters items: product revenue equals mart_category_performance | 1233131.72 | 1233131.72 | 0.005 | True |
| Category does not filter order headers (Total Orders unchanged) | 99441 | 99441 | 0 | True |
| Category does not filter payments (Payment Value unchanged) | 16008872.12 | 16008872.12 | 0.005 | True |
| Category does not filter order-level punctuality (Delay Rate unchanged) | 0.067779553 | 0.067779553 | 0.0000001 | True |
| Seller filters seller revenue: equals mart_seller_performance | 24487.03 | 24487.03 | 0.005 | True |
| Seller filters seller punctuality base: equals mart_seller_performance | 194 | 194 | 0 | True |
| Seller does not filter order headers (Total Orders unchanged) | 99441 | 99441 | 0 | True |
| Seller does not filter payments (Payment Value unchanged) | 16008872.12 | 16008872.12 | 0.005 | True |

### INT-02 Visual-level filters and ALLSELECTED

| check | expected | actual | tolerance | ok |
|---|---|---|---|---|
| Pareto Top 20: the visual keeps 20 categories | 20 | 20 | 0 | True |
| Pareto Top 20: cumulative share at category rank 20 equals mart (all 74 categories) | 0.8406497341 | 0.8406497341 | 0.0000001 | True |
| Pareto Top 20: categories whose cumulative share differs from mart | 0 | 0 | 0 | True |
| Customers by State: Top 10 filter keeps 10 states | 10 | 10 | 0 | True |
| Customers by State: Top 10 filter does not change SP customers | 39156 | 39156 | 0 | True |
| Seller Top 15: the visual keeps 15 sellers | 15 | 15 | 0 | True |
| Seller Top 15: sellers below 50 single-seller G′ orders | 0 | 0 | 0 | True |
| Seller Top 15: sellers not in the reference top 15 of eligible sellers | 0 | 0 | 0 | True |
| Historical Seller Revenue Rank: sellers ranked (mart_seller_performance) | 2970 | 2970 | 0 | True |
| Historical Seller Revenue Rank: sellers whose rank differs from mart revenue_rank | 0 | 0 | 0 | True |
| Historical Seller Revenue Rank ignores slicers (rank of the top seller in SP, trend window) | 1 | 1 | 0 | True |

### INT-03 Full-period and historical visuals ignore slicers

| check | expected | actual | tolerance | ok |
|---|---|---|---|---|
| Cohort mart (cohort customers) ignores period, state and category | 789093 | 789093 | 0 | True |
| Route mart (delivered orders) ignores period and state | 95203 | 95203 | 0 | True |
| Population mart ignores period and state | 382724 | 382724 | 0 | True |
| Seller mart (Pareto curve) ignores period, state and category | 2970 | 2970 | 0 | True |
| Historical Repeat Customer Rate ignores slicers | 0.030002785 | 0.030002785 | 0.0000001 | True |
| Historical Same-Day Repeat Share ignores slicers | 0.2959657265 | 0.2959657265 | 0.0000001 | True |
| Jan–Aug comparison ignores date slicers (GSV YoY Growth) | 1.4335826 | 1.433582605 | 0.0000001 | True |


## 6. Integridad de las exportaciones (SHA-256 frente a la Fase 5)

| Archivo | Idéntico |
|---|---|
| `dim_customer_person.csv` | Sí |
| `dim_date.csv` | Sí |
| `dim_product.csv` | Sí |
| `dim_seller.csv` | Sí |
| `fact_order_items.csv` | Sí |
| `fact_orders.csv` | Sí |
| `fact_payments.csv` | Sí |
| `fact_reviews.csv` | Sí |
| `mart_category_performance.csv` | Sí |
| `mart_cohort_retention.csv` | Sí |
| `mart_logistics_populations.csv` | Sí |
| `mart_monthly_kpis.csv` | Sí |
| `mart_route_logistics.csv` | Sí |
| `mart_satisfaction_by_delivery.csv` | Sí |
| `mart_seller_performance.csv` | Sí |
