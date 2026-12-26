USE Inspire11_Phase1;
GO

CREATE OR ALTER PROCEDURE Staging.usp_FullLoad_Superstore
    @SourceSchema NVARCHAR(128) = N'Landing',
    @SourceTable  NVARCHAR(128) = N'Superstore',
    @TargetSchema NVARCHAR(128) = N'Staging',
    @TargetTable  NVARCHAR(128) = N'Superstore'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ProcName     NVARCHAR(100) = LEFT(
                                COALESCE(
                                    OBJECT_SCHEMA_NAME(@@PROCID) + N'.' + OBJECT_NAME(@@PROCID),
                                    N'Staging.usp_FullLoad_Superstore'
                                ), 100);
    DECLARE @SourceName   NVARCHAR(100) = LEFT(@SourceSchema + N'.' + @SourceTable, 100);
    DECLARE @TargetName   NVARCHAR(100) = LEFT(@TargetSchema + N'.' + @TargetTable, 100);
    DECLARE @SourceQuoted NVARCHAR(520) = QUOTENAME(@SourceSchema) + N'.' + QUOTENAME(@SourceTable);
    DECLARE @TargetQuoted NVARCHAR(520) = QUOTENAME(@TargetSchema) + N'.' + QUOTENAME(@TargetTable);
    DECLARE @SQL          NVARCHAR(MAX);
    DECLARE @RowsAffected INT = 0;

    BEGIN TRY
        IF @SourceQuoted IS NULL OR @TargetQuoted IS NULL
            THROW 50001, N'Source and target schema/table names cannot be NULL.', 1;

        SET @SQL =
            N'TRUNCATE TABLE ' + @TargetQuoted + N'; ' +
            N'INSERT INTO ' + @TargetQuoted +
            N' SELECT * FROM ' + @SourceQuoted + N'; ' +
            N'SET @RowCountOut = @@ROWCOUNT;';

        BEGIN TRANSACTION;

        EXEC sys.sp_executesql
            @stmt        = @SQL,
            @params      = N'@RowCountOut INT OUTPUT',
            @RowCountOut = @RowsAffected OUTPUT;

        COMMIT TRANSACTION;

        INSERT INTO Audit.ETL_Log
            (ProcedureName, SourceTable, TargetTable, Status, RowsAffected, ErrorNumber, ErrorMessage, LoggedAt)
        VALUES
            (@ProcName, @SourceName, @TargetName, N'SUCCESS', @RowsAffected, NULL, NULL, SYSDATETIME());
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        INSERT INTO Audit.ETL_Log
            (ProcedureName, SourceTable, TargetTable, Status, RowsAffected, ErrorNumber, ErrorMessage, LoggedAt)
        VALUES
            (@ProcName, @SourceName, @TargetName, N'FAILED', 0, ERROR_NUMBER(), ERROR_MESSAGE(), SYSDATETIME());

        THROW;
    END CATCH
END;
GO
