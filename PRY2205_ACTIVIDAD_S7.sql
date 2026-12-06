
-- =============================================================================
-- CASO 1: BONIFICACIÓN DE TRABAJADORES
-- =============================================================================

-- 1. Creación de sinónimos privados requeridos
CREATE OR REPLACE SYNONYM syn_trabajador FOR trabajador;
CREATE OR REPLACE SYNONYM syn_bono_antiguedad FOR bono_antiguedad;
CREATE OR REPLACE SYNONYM syn_tickets_concierto FOR tickets_concierto;

-- 2. Inserción de resultados en la tabla DETALLE_BONIFICACIONES_TRABAJADOR

INSERT INTO detalle_bonificaciones_trabajador (
    num,
    rut,
    nombre_trabajador,
    sueldo_base,
    num_ticket,
    direccion,
    sistema_salud,
    monto,
    bonif_x_ticket,
    simulacion_x_ticket,
    simulacion_antiguedad
)
SELECT 
    seq_det_bonif.NEXTVAL AS num,
    t.numrut || '-' || t.dvrut AS rut,
    INITCAP(t.nombre || ' ' || t.appaterno || ' ' || t.apmaterno) AS nombre_trabajador,
    TO_CHAR(t.sueldo_base, '$999G999G999') AS sueldo_base,
    NVL(TO_CHAR(tc.nro_ticket), 'No hay info') AS num_ticket,
    t.direccion AS direccion,
    UPPER(i.nombre_isapre) AS sistema_salud,
    TO_CHAR(NVL(tc.monto_ticket, 0), '$999G999G999') AS monto,
    TO_CHAR(
        ROUND(
            CASE 
                WHEN tc.monto_ticket IS NULL OR tc.monto_ticket <= 50000 THEN 0
                WHEN tc.monto_ticket > 50000 AND tc.monto_ticket <= 100000 THEN tc.monto_ticket * 0.05
                WHEN tc.monto_ticket > 100000 THEN tc.monto_ticket * 0.07
            END
        ), '$999G999G999'
    ) AS bonif_x_ticket,
    TO_CHAR(
        ROUND(
            t.sueldo_base + 
            CASE 
                WHEN tc.monto_ticket IS NULL OR tc.monto_ticket <= 50000 THEN 0
                WHEN tc.monto_ticket > 50000 AND tc.monto_ticket <= 100000 THEN tc.monto_ticket * 0.05
                WHEN tc.monto_ticket > 100000 THEN tc.monto_ticket * 0.07
            END
        ), '$999G999G999'
    ) AS simulacion_x_ticket,
    TO_CHAR(
        ROUND(t.sueldo_base * (1 + NVL(ba.porcentaje, 0))), 
        '$999G999G999'
    ) AS simulacion_antiguedad
FROM syn_trabajador t
    JOIN isapre i ON t.cod_isapre = i.cod_isapre
    LEFT JOIN syn_tickets_concierto tc ON t.numrut = tc.numrut_t
    LEFT JOIN syn_bono_antiguedad ba 
        ON TRUNC(MONTHS_BETWEEN(SYSDATE, t.fecing) / 12) BETWEEN ba.limite_inferior AND ba.limite_superior
WHERE i.porc_descto_isapre > 4
  AND TRUNC(MONTHS_BETWEEN(SYSDATE, t.fecnac) / 12) < 50;

COMMIT;

-- 3. Consulta de verificación del reporte generado
SELECT *
FROM detalle_bonificaciones_trabajador
ORDER BY monto DESC, nombre_trabajador ASC;


-- =============================================================================
-- CASO 2: VISTAS Y OPTIMIZACIÓN DE CONSULTAS
-- =============================================================================

-- -----------------------------------------------------------------------------
-- ETAPA 1: VISTA V_AUMENTOS_ESTUDIOS
-- -----------------------------------------------------------------------------

-- 1. Creación de 2 sinónimos privados adicionales
CREATE OR REPLACE SYNONYM syn_bono_escolar FOR bono_escolar;
CREATE OR REPLACE SYNONYM syn_asignacion_familiar FOR asignacion_familiar;

-- 2. Creación de la vista de lectura V_AUMENTOS_ESTUDIOS
CREATE OR REPLACE VIEW v_aumentos_estudios AS
SELECT 
    TO_CHAR(t.numrut, '99G999G999') AS rut_trabajador,
    INITCAP(t.nombre || ' ' || t.appaterno || ' ' || t.apmaterno) AS trabajador,
    UPPER(be.descrip) AS descrip,
    LPAD(be.porc_bono, 7, '0') AS pct_estudios,
    t.sueldo_base AS sueldo_actual,
    ROUND(t.sueldo_base * (be.porc_bono / 100)) AS aumento,
    TO_CHAR(ROUND(t.sueldo_base * (1 + (be.porc_bono / 100))), '$999G999G999') AS sueldo_aumentado
FROM syn_trabajador t
    JOIN syn_bono_escolar be ON t.id_escolaridad_t = be.id_escolar
    JOIN tipo_trabajador tt ON t.id_categoria_t = tt.id_categoria
WHERE UPPER(tt.desc_categoria) = 'CAJERO'
   OR t.numrut IN (
       SELECT numrut_t
       FROM syn_asignacion_familiar
       GROUP BY numrut_t
       HAVING COUNT(*) IN (1, 2)
   )
WITH READ ONLY;

-- 3. Consulta de verificación de la vista
SELECT * 
FROM v_aumentos_estudios 
ORDER BY 4 ASC, 1 ASC;


-- -----------------------------------------------------------------------------
-- ETAPA 2: OPTIMIZACIÓN DE CONSULTAS (ÍNDICES)
-- -----------------------------------------------------------------------------

-- 1. Índice B-Tree para búsquedas directas por apellido materno
CREATE INDEX idx_trabajador_apm 
ON trabajador (apmaterno);

-- 2. Índice basado en función (Function-Based Index) para búsquedas con UPPER 
CREATE INDEX idx_trabajador_apm_2 
ON trabajador (UPPER(apmaterno));

-- Consultas de prueba para verificar el Plan de Ejecución 
SELECT numrut, fecnac, t.nombre, appaterno, t.apmaterno
FROM trabajador t JOIN isapre i
    ON (i.cod_isapre = t.cod_isapre)
WHERE t.apmaterno = 'CASTILLO'
ORDER BY 3;

SELECT numrut, fecnac, t.nombre, appaterno, t.apmaterno
FROM trabajador t JOIN isapre i
    ON (i.cod_isapre = t.cod_isapre)
WHERE UPPER(t.apmaterno) = 'CASTILLO'
ORDER BY 3;