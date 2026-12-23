-- =============================================================================
-- 00_setup/00_checks.sql
-- Comprobaciones del entorno antes de construir la base de datos.
-- src/sql_database.check_environment ejecuta cada consulta y compara el resultado
-- con el valor esperado. Si falta alguna función matemática, la registra desde el
-- módulo estándar math de Python (sin dependencias nuevas).
-- =============================================================================

-- name: sqlite_version
-- Versión mínima 3.44.0: tablas STRICT (3.37) y ORDER BY dentro de group_concat (3.44).
SELECT sqlite_version() AS sqlite_version;

-- name: math_functions
-- Funciones necesarias para el intervalo de Wilson (sqrt) y la distancia Haversine.
SELECT
    sqrt(16.0)     AS sqrt_16,
    sin(0.0)       AS sin_0,
    cos(0.0)       AS cos_0,
    asin(1.0)      AS asin_1,
    radians(180.0) AS radians_180;

-- name: foreign_keys
-- Las claves foráneas solo se validan si están activadas en la conexión.
PRAGMA foreign_keys;
