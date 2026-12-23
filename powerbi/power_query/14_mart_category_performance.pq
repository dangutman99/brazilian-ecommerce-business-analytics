// mart_category_performance: Tabla oculta de validación: métricas por categoría (74 filas).
// Nombre de la consulta: mart_category_performance
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\mart_category_performance.csv"),
        [Delimiter = ",", Columns = 15, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"category_label", "items_sold", "orders", "products", "product_revenue", "freight_revenue", "gross_sales_value", "avg_price", "median_price", "product_revenue_share_pct", "items_sold_share_pct", "revenue_rank", "items_rank", "orders_rank", "cumulative_revenue_share_pct"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de mart_category_performance.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"category_label", type text},
            {"items_sold", Int64.Type},
            {"orders", Int64.Type},
            {"products", Int64.Type},
            {"product_revenue", type number},
            {"freight_revenue", type number},
            {"gross_sales_value", type number},
            {"avg_price", type number},
            {"median_price", type number},
            {"product_revenue_share_pct", type number},
            {"items_sold_share_pct", type number},
            {"revenue_rank", Int64.Type},
            {"items_rank", Int64.Type},
            {"orders_rank", Int64.Type},
            {"cumulative_revenue_share_pct", type number}
        },
        "en-US"
    )
in
    TypedColumns
