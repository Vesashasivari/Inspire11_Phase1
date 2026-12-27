SELECT COUNT(*) AS BeforeCount FROM Staging.Superstore;

BEGIN TRAN;
    EXEC Staging.usp_Append_Superstore;
    SELECT COUNT(*) AS AfterAppend_InsideTran FROM Staging.Superstore;
ROLLBACK;

SELECT COUNT(*) AS AfterRollback FROM Staging.Superstore;
BEGIN TRAN;
    EXEC Staging.usp_Append_Superstore;
    SELECT COUNT(*) AS InsideTranCount FROM Staging.Superstore;
    SELECT TOP 1 * FROM Audit.ETL_Log ORDER BY LogID DESC;
ROLLBACK;

SELECT COUNT(*) AS AfterRollback FROM Staging.Superstore;