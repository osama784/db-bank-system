-- ============================================================================
-- File        : sql/05_amjad/15_memory_components.sql
-- Owner       : Amjad (Step 5)
-- Task        : A3 actual allocated size of every memory component
-- Run as      : SYSDBA (V$ views) - any container; queries filter CON_ID = 0:
--               docker exec -i oracle-bank sqlplus -S / as sysdba "@/work/sql/05_amjad/15_memory_components.sql"
-- Prereq      : database OPEN; nobody else needs to be connected
-- Rerun       : safe - read-only queries
-- Outputs     : /work/outputs/05_amjad/A3_*.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON

SPOOL /work/outputs/05_amjad/A3_memory_dynamic_components.txt
PROMPT ============================================================================
PROMPT A3 - V$MEMORY_DYNAMIC_COMPONENTS (currently allocated dynamic memory)
PROMPT ============================================================================
COLUMN component FORMAT A32
COLUMN last_oper_type FORMAT A16
SELECT component,
       ROUND(current_size/1024/1024, 2) AS current_mb,
       ROUND(min_size/1024/1024, 2)     AS min_mb,
       ROUND(max_size/1024/1024, 2)     AS max_mb,
       last_oper_type,
       last_oper_time
FROM   v$memory_dynamic_components
WHERE  current_size > 0
AND    con_id = 0
ORDER  BY current_size DESC;
SPOOL OFF

SPOOL /work/outputs/05_amjad/A3_sgainfo.txt
PROMPT ============================================================================
PROMPT A3 - V$SGAINFO
PROMPT ============================================================================
COLUMN name FORMAT A32
SELECT name, ROUND(bytes/1024/1024, 2) AS size_mb
FROM   v$sgainfo
WHERE  con_id = 0
ORDER  BY bytes DESC;
SPOOL OFF

SPOOL /work/outputs/05_amjad/A3_sga.txt
PROMPT ============================================================================
PROMPT A3 - V$SGA
PROMPT ============================================================================
SELECT name, ROUND(value/1024/1024, 2) AS size_mb
FROM   v$sga
WHERE  con_id = 0;
SPOOL OFF

SPOOL /work/outputs/05_amjad/A3_pgastat.txt
PROMPT ============================================================================
PROMPT A3 - V$PGASTAT
PROMPT ============================================================================
SELECT name, ROUND(value/1024/1024, 2) AS size_mb
FROM   v$pgastat
WHERE  name IN (
         'aggregate PGA target parameter',
         'aggregate PGA auto target',
         'total PGA inuse',
         'total PGA allocated',
         'maximum PGA allocated',
         'total freeable PGA memory'
       )
AND    con_id = 0;
SPOOL OFF

SPOOL /work/outputs/05_amjad/A3_memory_parameters.txt
PROMPT ============================================================================
PROMPT A3 - Memory initialization parameters
PROMPT ============================================================================
SELECT name, value
FROM   v$parameter
WHERE  name IN ('sga_target','sga_max_size','pga_aggregate_target','memory_target','memory_max_target')
ORDER  BY name;
SPOOL OFF

PROMPT 15_memory_components.sql finished.
EXIT
