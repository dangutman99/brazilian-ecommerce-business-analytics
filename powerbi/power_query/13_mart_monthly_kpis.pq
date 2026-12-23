// mart_monthly_kpis: Tabla oculta de validación: KPIs mensuales del periodo de tendencias (20 filas).
// Nombre de la consulta: mart_monthly_kpis
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\mart_monthly_kpis.csv"),
        [Delimiter = ",", Columns = 32, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"year_month", "orders", "delivered_orders", "canceled_or_unavailable_orders", "delivered_pct", "product_revenue", "freight_revenue", "gross_sales_value", "product_aov", "total_aov", "gross_sales_mom_pct", "cumulative_gross_sales_value", "gross_sales_3m_moving_avg", "late_orders_g_prime", "delivered_orders_g_prime", "late_rate_pct_g_prime", "ci95_low_pct_g_prime", "ci95_high_pct_g_prime", "late_orders_g", "delivered_orders_g", "late_rate_pct_g", "orders_e", "median_delivery_days_e", "mean_delivery_days_e", "mean_estimated_days_e", "undelivered_pct_of_orders", "reviews", "mean_review_score", "active_customers", "new_customers", "returning_customers", "returning_pct"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de mart_monthly_kpis.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"year_month", type text},
            {"orders", Int64.Type},
            {"delivered_orders", Int64.Type},
            {"canceled_or_unavailable_orders", Int64.Type},
            {"delivered_pct", type number},
            {"product_revenue", type number},
            {"freight_revenue", type number},
            {"gross_sales_value", type number},
            {"product_aov", type number},
            {"total_aov", type number},
            {"gross_sales_mom_pct", type number},
            {"cumulative_gross_sales_value", type number},
            {"gross_sales_3m_moving_avg", type number},
            {"late_orders_g_prime", Int64.Type},
            {"delivered_orders_g_prime", Int64.Type},
            {"late_rate_pct_g_prime", type number},
            {"ci95_low_pct_g_prime", type number},
            {"ci95_high_pct_g_prime", type number},
            {"late_orders_g", Int64.Type},
            {"delivered_orders_g", Int64.Type},
            {"late_rate_pct_g", type number},
            {"orders_e", Int64.Type},
            {"median_delivery_days_e", type number},
            {"mean_delivery_days_e", type number},
            {"mean_estimated_days_e", type number},
            {"undelivered_pct_of_orders", type number},
            {"reviews", Int64.Type},
            {"mean_review_score", type number},
            {"active_customers", Int64.Type},
            {"new_customers", Int64.Type},
            {"returning_customers", Int64.Type},
            {"returning_pct", type number}
        },
        "en-US"
    )
in
    TypedColumns
