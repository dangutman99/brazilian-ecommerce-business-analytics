// order_value_bands: tabla estática de tramos de Gross Sales Value por pedido (mismos límites que q1_5,
// cerrados por la derecha: (0, 50], (50, 100], (100, 200], (200, 500], (500, 1.000], > 1.000).
// Tabla desconectada para la medida Delivered Orders in Value Band; no tiene relaciones.
// Nombre de la consulta: order_value_bands
let
    Source = #table(
        type table [band_order = Int64.Type, order_value_band = text, lower_bound = number, upper_bound = nullable number],
        {
            {1, "0-50", 0, 50},
            {2, "50-100", 50, 100},
            {3, "100-200", 100, 200},
            {4, "200-500", 200, 500},
            {5, "500-1,000", 500, 1000},
            {6, ">1,000", 1000, null}
        }
    )
in
    Source
