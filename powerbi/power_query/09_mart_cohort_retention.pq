// mart_cohort_retention: Mart desconectado (periodo completo): cohorte × meses desde la primera compra (278 filas).
// Nombre de la consulta: mart_cohort_retention
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\mart_cohort_retention.csv"),
        [Delimiter = ",", Columns = 7, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"cohort_month", "months_since_first_purchase", "activity_month", "cohort_size", "active_customers", "retention_pct", "is_cohort_in_trend_period"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de mart_cohort_retention.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"cohort_month", type text},
            {"months_since_first_purchase", Int64.Type},
            {"activity_month", type text},
            {"cohort_size", Int64.Type},
            {"active_customers", Int64.Type},
            {"retention_pct", type number},
            {"is_cohort_in_trend_period", Int64.Type}
        },
        "en-US"
    )
in
    TypedColumns
