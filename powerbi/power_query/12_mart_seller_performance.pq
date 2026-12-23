// mart_seller_performance: Mart desconectado (periodo completo): curva de Pareto de vendedores y referencia de validación (2.970 filas).
// Nombre de la consulta: mart_seller_performance
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\mart_seller_performance.csv"),
        [Delimiter = ",", Columns = 21, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"seller_id", "seller_state", "seller_city", "items_sold", "orders", "product_revenue", "freight_revenue", "gross_sales_value", "product_revenue_share_pct", "revenue_rank", "cumulative_revenue_share_pct", "single_seller_orders_g_prime", "late_orders_g_prime", "late_rate_pct_g_prime", "ci95_low_pct_g_prime", "ci95_high_pct_g_prime", "single_seller_orders_e", "median_delivery_days_e", "single_seller_reviews", "mean_review_score", "score_1_pct"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de mart_seller_performance.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"seller_id", type text},
            {"seller_state", type text},
            {"seller_city", type text},
            {"items_sold", Int64.Type},
            {"orders", Int64.Type},
            {"product_revenue", type number},
            {"freight_revenue", type number},
            {"gross_sales_value", type number},
            {"product_revenue_share_pct", type number},
            {"revenue_rank", Int64.Type},
            {"cumulative_revenue_share_pct", type number},
            {"single_seller_orders_g_prime", Int64.Type},
            {"late_orders_g_prime", Int64.Type},
            {"late_rate_pct_g_prime", type number},
            {"ci95_low_pct_g_prime", type number},
            {"ci95_high_pct_g_prime", type number},
            {"single_seller_orders_e", Int64.Type},
            {"median_delivery_days_e", type number},
            {"single_seller_reviews", Int64.Type},
            {"mean_review_score", type number},
            {"score_1_pct", type number}
        },
        "en-US"
    )
in
    TypedColumns
