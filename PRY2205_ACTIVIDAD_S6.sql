
-- =====================================================
-- CASO 1: REPORTERÍA DE CLIENTES
-- =====================================================
SELECT 
    INITCAP(c.pnombre || ' ' || c.appaterno || NVL2(c.apmaterno, ' ' || c.apmaterno, '')) AS "Nombre Cliente",
    TO_CHAR(c.numrun, '99G999G999', 'NLS_NUMERIC_CHARACTERS='',.''') || '-' || UPPER(c.dvrun) AS "RUT Cliente",
    UPPER(TO_CHAR(c.fecha_inscripcion, 'MON-YYYY', 'NLS_DATE_LANGUAGE=SPANISH')) AS "Fecha Inscripción",
    CASE 
        WHEN c.cod_region IN (1, 2, 3, 4, 15) THEN 'Zona Norte'
        WHEN c.cod_region IN (5, 6, 7, 8, 13, 16) THEN 'Zona Centro'
        WHEN c.cod_region IN (9, 10, 11, 12, 14) THEN 'Zona Sur'
        ELSE 'Sin Clasificar'
    END AS "Zona cliente",
    tc.nombre_tipo_cliente AS "Tipo cliente",
    COUNT(ttc.nro_transaccion) AS "Transacciones",
    t.nro_tarjeta AS "Número tarjeta",
    TO_CHAR(t.cupo_compra, '$999G999G999', 'NLS_NUMERIC_CHARACTERS='',.''') AS "Cupo compra",
    TO_CHAR(t.cupo_disp_compra, '$999G999G999', 'NLS_NUMERIC_CHARACTERS='',.''') AS "Cupo disponible",
    CASE 
        WHEN NVL(t.cupo_compra, 0) = 0 THEN 0
        ELSE ROUND((t.cupo_disp_compra / t.cupo_compra) * 100)
    END AS "Disponibilidad %"
FROM cliente c
JOIN tipo_cliente tc 
    ON c.cod_tipo_cliente = tc.cod_tipo_cliente
JOIN tarjeta_cliente t 
    ON c.numrun = t.numrun
JOIN transaccion_tarjeta_cliente ttc 
    ON t.nro_tarjeta = ttc.nro_tarjeta
WHERE EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
  AND t.nro_tarjeta IN (
      SELECT nro_tarjeta
      FROM transaccion_tarjeta_cliente
      WHERE EXTRACT(YEAR FROM fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
      GROUP BY nro_tarjeta
      HAVING COUNT(nro_transaccion) >= &CANTIDAD_MINIMA_TRANSACCIONES
      INTERSECT
      SELECT tr.nro_tarjeta
      FROM transaccion_tarjeta_cliente tr
      JOIN tipo_transaccion_tarjeta ttt 
          ON tr.cod_tptran_tarjeta = ttt.cod_tptran_tarjeta
      WHERE EXTRACT(YEAR FROM tr.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
        AND UPPER(ttt.nombre_tptran_tarjeta) IN ('AVANCE EN EFECTIVO', 'SÚPER AVANCE EN EFECTIVO')
  )
GROUP BY 
    c.pnombre, 
    c.appaterno, 
    c.apmaterno, 
    c.numrun, 
    c.dvrun, 
    c.fecha_inscripcion, 
    c.cod_region, 
    tc.nombre_tipo_cliente, 
    t.nro_tarjeta, 
    t.cupo_compra, 
    t.cupo_disp_compra
ORDER BY 
    "Transacciones" DESC, 
    "Zona cliente" ASC, 
    "Nombre Cliente" ASC;


-- =====================================================
-- CASO 2: RESUMEN DE COMPRA
-- =====================================================
INSERT INTO resumen_compra_avance_puntos (
    run_cliente,
    nombre_cliente,
    monto_compras_avances,
    categorizacion_cliente,
    puntos
)
SELECT 
    TRIM(TO_CHAR(c.numrun, '09G999G999', 'NLS_NUMERIC_CHARACTERS='',.''')) || '-' || LOWER(c.dvrun) AS "RUN_CLIENTE",
    INITCAP(
        c.pnombre || ' ' || 
        NVL(c.snombre, '') || ' ' || 
        c.appaterno || 
        NVL2(c.apmaterno, ' ' || c.apmaterno, '')
    ) AS "NOMBRE_CLIENTE",
    TRIM(TO_CHAR(
        NVL(SUM(CASE 
            WHEN EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1 
            THEN ttc.monto_transaccion 
            ELSE 0 
        END), 0), 
        '$999G999G999', 
        'NLS_NUMERIC_CHARACTERS='',.'''
    )) AS "MONTO_COMPRAS_AVANCES",
    CASE 
        WHEN NVL(SUM(CASE WHEN EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1 THEN ttc.monto_transaccion ELSE 0 END), 0) BETWEEN 0 AND 99999 
            THEN 'SIN CATEGORIA'
        WHEN NVL(SUM(CASE WHEN EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1 THEN ttc.monto_transaccion ELSE 0 END), 0) BETWEEN 100000 AND 1000000 
            THEN 'BRONCE'
        WHEN NVL(SUM(CASE WHEN EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1 THEN ttc.monto_transaccion ELSE 0 END), 0) BETWEEN 1000001 AND 4000000 
            THEN 'PLATA'
        WHEN NVL(SUM(CASE WHEN EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1 THEN ttc.monto_transaccion ELSE 0 END), 0) BETWEEN 4000001 AND 8000000 
            THEN 'SILVER'
        WHEN NVL(SUM(CASE WHEN EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1 THEN ttc.monto_transaccion ELSE 0 END), 0) BETWEEN 8000001 AND 15000000 
            THEN 'GOLD'
        ELSE 'PLATINUM'
    END AS "CATEGORIZACION_CLIENTE",
    0 AS "PUNTOS"
FROM cliente c
JOIN tarjeta_cliente t 
    ON c.numrun = t.numrun
LEFT JOIN transaccion_tarjeta_cliente ttc 
    ON t.nro_tarjeta = ttc.nro_tarjeta
WHERE EXTRACT(YEAR FROM c.fecha_inscripcion) BETWEEN EXTRACT(YEAR FROM SYSDATE) - 10 AND EXTRACT(YEAR FROM SYSDATE) - 1
GROUP BY 
    c.numrun, 
    c.dvrun, 
    c.pnombre, 
    c.snombre, 
    c.appaterno, 
    c.apmaterno;

COMMIT;

-- Consulta de verificación del Caso 2
SELECT * 
FROM resumen_compra_avance_puntos 
ORDER BY nombre_cliente ASC;


-- =====================================================
-- CASO 3: CÁLCULO DE PUNTOS
-- =====================================================
UPDATE resumen_compra_avance_puntos rcap
SET puntos = (
    SELECT NVL(ROUND((SUM(ttc.monto_transaccion) / 10000) * 250), 0)
    FROM cliente c
    JOIN tarjeta_cliente t 
        ON c.numrun = t.numrun
    JOIN transaccion_tarjeta_cliente ttc 
        ON t.nro_tarjeta = ttc.nro_tarjeta
    WHERE TRIM(TO_CHAR(c.numrun, '09G999G999', 'NLS_NUMERIC_CHARACTERS='',.''')) || '-' || LOWER(c.dvrun) = rcap.run_cliente
      AND EXTRACT(YEAR FROM ttc.fecha_transaccion) = EXTRACT(YEAR FROM SYSDATE) - 1
    GROUP BY c.numrun
)
WHERE rcap.categorizacion_cliente <> 'SIN CATEGORIA'
  AND rcap.run_cliente IN (
      SELECT TRIM(TO_CHAR(c.numrun, '09G999G999', 'NLS_NUMERIC_CHARACTERS='',.''')) || '-' || LOWER(c.dvrun)
      FROM cliente c
      JOIN tarjeta_cliente t 
          ON c.numrun = t.numrun
      WHERE t.cupo_compra >= 1000000
  );

COMMIT;

-- Consulta de verificación del Caso 3
SELECT * 
FROM resumen_compra_avance_puntos 
ORDER BY nombre_cliente ASC;