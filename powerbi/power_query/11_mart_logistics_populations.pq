// mart_logistics_populations: Mart desconectado (periodo completo): sensibilidad de las poblaciones A, G′, G y E (4 filas).
// Nombre de la consulta: mart_logistics_populations
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\mart_logistics_populations.csv"),
        [Delimiter = ",", Columns = 13, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"population_order", "population", "definition", "population_use", "late_orders", "delivered_orders", "late_rate_pct", "ci95_low_pct", "ci95_high_pct", "excluded_vs_a", "late_orders_excluded_vs_a", "median_delivery_days", "mean_delivery_days"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de mart_logistics_populations.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"population_order", Int64.Type},
            {"population", type text},
            {"definition", type text},
            {"population_use", type text},
            {"late_orders", Int64.Type},
            {"delivered_orders", Int64.Type},
            {"late_rate_pct", type number},
            {"ci95_low_pct", type number},
            {"ci95_high_pct", type number},
            {"excluded_vs_a", Int64.Type},
            {"late_orders_excluded_vs_a", Int64.Type},
            {"median_delivery_days", type number},
            {"mean_delivery_days", type number}
        },
        "en-US"
    )
in
    TypedColumns
