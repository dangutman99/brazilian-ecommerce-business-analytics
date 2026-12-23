// mart_satisfaction_by_delivery: Tabla oculta de validación: satisfacción por resultado de la entrega y momento de la valoración (12 filas).
// Nombre de la consulta: mart_satisfaction_by_delivery
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\mart_satisfaction_by_delivery.csv"),
        [Delimiter = ",", Columns = 9, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"delivery_outcome", "review_timing", "promise_status_at_answer", "reviews", "reviews_share_pct", "mean_score", "median_score", "score_1_pct", "score_5_pct"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de mart_satisfaction_by_delivery.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"delivery_outcome", type text},
            {"review_timing", type text},
            {"promise_status_at_answer", type text},
            {"reviews", Int64.Type},
            {"reviews_share_pct", type number},
            {"mean_score", type number},
            {"median_score", type number},
            {"score_1_pct", type number},
            {"score_5_pct", type number}
        },
        "en-US"
    )
in
    TypedColumns
