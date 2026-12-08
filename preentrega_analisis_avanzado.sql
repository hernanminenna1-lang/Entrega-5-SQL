-- =====================================================================
-- Pre-entrega: análisis avanzado de ventas con CTEs y Window Functions
-- Base: retail_project (PostgreSQL)
-- Problema de negocio: ver, mes a mes y por categoría, cuánto se vende,
-- qué categoría lidera cada mes, cómo crecen las ventas acumuladas y si
-- cada mes estuvo por encima o por debajo del promedio de su categoría.
-- =====================================================================

-- ---------------------------------------------------------------------
-- CTE 1: ventas_mensuales
-- Lleva todo al mismo nivel de detalle (una fila por mes y categoría).
-- La venta total se calcula como cantidad x precio, porque la tabla
-- ventas no guarda el monto. DATE_TRUNC('month', ...) convierte cada
-- fecha en el primer día de su mes, así se pueden agrupar.
-- ---------------------------------------------------------------------
WITH ventas_mensuales AS (
    SELECT DATE_TRUNC('month', v.fecha_venta)::date AS mes,
           cat.nombre                               AS categoria,
           SUM(v.cantidad * p.precio)               AS venta_total
    FROM ventas v
    JOIN productos p    ON p.id_product = v.id_product
    JOIN categorias cat ON cat.id_categoria = p.id_categoria
    -- Se repiten las expresiones (y no los alias) porque "categoria" también
    -- es una columna de productos y PostgreSQL la tomaría en lugar del alias.
    GROUP BY DATE_TRUNC('month', v.fecha_venta)::date, cat.nombre
),

-- ---------------------------------------------------------------------
-- CTE 2: metricas_ventana
-- Calcula tres métricas sobre ventas_mensuales sin perder filas:
--  * ranking_mes: posición de la categoría dentro de cada mes (1 = la
--    que más vendió). Se particiona por mes para comparar categorías
--    del mismo período.
--  * acumulado_categoria: running total de cada categoría a lo largo de
--    los meses. Se particiona por categoría y se ordena por mes; sin ese
--    ORDER BY daría el total general en todas las filas.
--  * promedio_categoria: promedio histórico de la categoría. Se
--    particiona por categoría y no lleva ORDER BY a propósito, para que
--    promedie todos los meses y no solo los anteriores.
-- ---------------------------------------------------------------------
metricas_ventana AS (
    SELECT mes,
           categoria,
           venta_total,
           RANK() OVER (PARTITION BY mes ORDER BY venta_total DESC) AS ranking_mes,
           SUM(venta_total) OVER (PARTITION BY categoria ORDER BY mes) AS acumulado_categoria,
           AVG(venta_total) OVER (PARTITION BY categoria)              AS promedio_categoria
    FROM ventas_mensuales
)

-- ---------------------------------------------------------------------
-- Consulta final: reporte con las cinco columnas pedidas.
-- La comparativa responde si el mes estuvo a la altura del promedio
-- histórico de su categoría. Decisión de negocio: una venta exactamente
-- igual al promedio se considera 'Exitoso' (>=), así la columna siempre
-- devuelve una de las dos etiquetas.
-- ---------------------------------------------------------------------
SELECT mes,
       categoria,
       venta_total,
       ranking_mes,
       acumulado_categoria,
       CASE
           WHEN venta_total >= promedio_categoria THEN 'Exitoso'
           ELSE 'Bajo el promedio'
       END AS comparativa
FROM metricas_ventana
ORDER BY mes, ranking_mes;
