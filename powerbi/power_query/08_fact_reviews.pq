// fact_reviews: Hecho de valoraciones: una fila por review_id + order_id (99.224). Las medidas usan is_latest_review = 1 (D5).
// Nombre de la consulta: fact_reviews
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\fact_reviews.csv"),
        [Delimiter = ",", Columns = 8, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"review_id", "order_id", "review_score", "review_creation_date", "review_answer_timestamp", "has_comment", "is_latest_review", "is_review_before_purchase"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de fact_reviews.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"review_id", type text},
            {"order_id", type text},
            {"review_score", Int64.Type},
            {"review_creation_date", type datetime},
            {"review_answer_timestamp", type datetime},
            {"has_comment", Int64.Type},
            {"is_latest_review", Int64.Type},
            {"is_review_before_purchase", Int64.Type}
        },
        "en-US"
    )
in
    TypedColumns
