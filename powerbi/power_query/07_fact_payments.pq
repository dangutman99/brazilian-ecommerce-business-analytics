// fact_payments: Hecho de pagos: una fila por order_id + payment_sequential (103.886). payment_value nunca es venta.
// Nombre de la consulta: fact_payments
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\fact_payments.csv"),
        [Delimiter = ",", Columns = 6, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"order_id", "payment_sequential", "payment_type", "payment_installments", "payment_value", "has_invalid_installments"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de fact_payments.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"order_id", type text},
            {"payment_sequential", Int64.Type},
            {"payment_type", type text},
            {"payment_installments", Int64.Type},
            {"payment_value", Currency.Type},
            {"has_invalid_installments", Int64.Type}
        },
        "en-US"
    ),
    // Columna de presentación: Grupo de cuotas (01-09, 10+; misma regla que q5_3)
    AddedInstallmentsGroup = Table.AddColumn(TypedColumns, "installments_group", each if [payment_installments] >= 10 then "10+" else Text.PadStart(Text.From([payment_installments]), 2, "0"), type text)
in
    AddedInstallmentsGroup
