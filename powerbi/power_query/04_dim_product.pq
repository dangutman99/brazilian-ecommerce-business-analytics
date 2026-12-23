// dim_product: Dimensión de productos: una fila por product_id (32.951), con category_label ('unknown' sin categoría).
// Nombre de la consulta: dim_product
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\dim_product.csv"),
        [Delimiter = ",", Columns = 13, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"product_id", "product_category_name", "product_category_name_english", "category_label", "is_manual_translation", "product_name_length", "product_description_length", "product_photos_qty", "product_weight_g", "product_length_cm", "product_height_cm", "product_width_cm", "has_invalid_measurements"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de dim_product.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"product_id", type text},
            {"product_category_name", type text},
            {"product_category_name_english", type text},
            {"category_label", type text},
            {"is_manual_translation", Int64.Type},
            {"product_name_length", Int64.Type},
            {"product_description_length", Int64.Type},
            {"product_photos_qty", Int64.Type},
            {"product_weight_g", Int64.Type},
            {"product_length_cm", Int64.Type},
            {"product_height_cm", Int64.Type},
            {"product_width_cm", Int64.Type},
            {"has_invalid_measurements", Int64.Type}
        },
        "en-US"
    )
in
    TypedColumns
