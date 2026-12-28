USE Inspire11_Phase1;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'Config')
    EXEC(N'CREATE SCHEMA Config;');
GO

IF OBJECT_ID(N'Config.ETL_Watermark', N'U') IS NULL
BEGIN
    CREATE TABLE Config.ETL_Watermark (
        TargetTable        NVARCHAR(128) NOT NULL PRIMARY KEY,
        WatermarkColumn    NVARCHAR(128) NOT NULL,
        LastWatermarkValue INT           NOT NULL,
        LastRunAt          DATETIME2     NOT NULL DEFAULT SYSDATETIME()
    );
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM Config.ETL_Watermark
    WHERE TargetTable = N'Staging.Superstore'
)
BEGIN
    INSERT INTO Config.ETL_Watermark (TargetTable, WatermarkColumn, LastWatermarkValue, LastRunAt)
    VALUES (
        N'Staging.Superstore',
        N'Row_ID',
        ISNULL((SELECT MAX(Row_ID) FROM Staging.Superstore), 0),
        SYSDATETIME()
    );
END;
GO

CREATE OR ALTER PROCEDURE Staging.usp_IncrementalLoad_Superstore
    @SourceSchema    NVARCHAR(128) = N'Landing',
    @SourceTable     NVARCHAR(128) = N'Superstore',
    @TargetSchema    NVARCHAR(128) = N'Staging',
    @TargetTable     NVARCHAR(128) = N'Superstore',
    @WatermarkColumn NVARCHAR(128) = N'Row_ID'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ProcName         NVARCHAR(100) = LEFT(
                                    COALESCE(
                                        OBJECT_SCHEMA_NAME(@@PROCID) + N'.' + OBJECT_NAME(@@PROCID),
                                        N'Staging.usp_IncrementalLoad_Superstore'
                                    ), 100);
    DECLARE @SourceName       NVARCHAR(100) = LEFT(@SourceSchema + N'.' + @SourceTable, 100);
    DECLARE @TargetName       NVARCHAR(100) = LEFT(@TargetSchema + N'.' + @TargetTable, 100);
    DECLARE @SourceQuoted     NVARCHAR(520) = QUOTENAME(@SourceSchema) + N'.' + QUOTENAME(@SourceTable);
    DECLARE @TargetQuoted     NVARCHAR(520) = QUOTENAME(@TargetSchema) + N'.' + QUOTENAME(@TargetTable);
    DECLARE @WatermarkQuoted  NVARCHAR(260) = QUOTENAME(@WatermarkColumn);
    DECLARE @LastWatermark    INT = 0;
    DECLARE @NewWatermark     INT = 0;
    DECLARE @RowsAffected     INT = 0;
    DECLARE @SQL              NVARCHAR(MAX);

    BEGIN TRY
        IF @SourceQuoted IS NULL OR @TargetQuoted IS NULL OR @WatermarkQuoted IS NULL
            THROW 50001, N'Source, target, and watermark identifiers cannot be NULL.', 1;

        SELECT @LastWatermark = LastWatermarkValue
        FROM Config.ETL_Watermark
        WHERE TargetTable = @TargetName;

        SET @LastWatermark = ISNULL(@LastWatermark, 0);

        SET @SQL =
            CAST(N'INSERT INTO ' AS NVARCHAR(MAX)) + @TargetQuoted + N' ( ' +
            N'    Row_ID, Order_ID, Order_Date, Ship_Date, Ship_Mode, ' +
            N'    Customer_ID, Customer_Name, Segment, Country, City, ' +
            N'    State, Postal_Code, Region, Product_ID, Category, ' +
            N'    Sub_Category, Product_Name, Sales, Quantity, Discount, Profit ' +
            N') ' +
            N'SELECT ' +
            N'    S.Row_ID, S.Order_ID, S.Order_Date, S.Ship_Date, S.Ship_Mode, ' +
            N'    S.Customer_ID, S.Customer_Name, S.Segment, S.Country, S.City, ' +
            N'    S.State, S.Postal_Code, S.Region, S.Product_ID, S.Category, ' +
            N'    S.Sub_Category, S.Product_Name, S.Sales, S.Quantity, S.Discount, S.Profit ' +
            N'FROM ' + @SourceQuoted + N' AS S ' +
            N'WHERE S.' + @WatermarkQuoted + N' > @LastWatermarkIn ' +
            N'  AND NOT EXISTS ( ' +
            N'      SELECT 1 FROM ' + @TargetQuoted + N' AS T ' +
            N'      WHERE T.Row_ID = S.Row_ID ' +
            N'  ); ' +
            N'SET @RowCountOut = @@ROWCOUNT; ' +
            N'SELECT @NewWatermarkOut = ISNULL(MAX(S.' + @WatermarkQuoted + N'), @LastWatermarkIn) ' +
            N'FROM ' + @SourceQuoted + N' AS S ' +
            N'WHERE S.' + @WatermarkQuoted + N' > @LastWatermarkIn;';

        BEGIN TRANSACTION;

        EXEC sys.sp_executesql
            @stmt            = @SQL,
            @params          = N'@LastWatermarkIn INT, @RowCountOut INT OUTPUT, @NewWatermarkOut INT OUTPUT',
            @LastWatermarkIn = @LastWatermark,
            @RowCountOut     = @RowsAffected OUTPUT,
            @NewWatermarkOut = @NewWatermark OUTPUT;

        IF @NewWatermark > @LastWatermark
        BEGIN
            IF EXISTS (SELECT 1 FROM Config.ETL_Watermark WHERE TargetTable = @TargetName)
                UPDATE Config.ETL_Watermark
                SET WatermarkColumn    = @WatermarkColumn,
                    LastWatermarkValue = @NewWatermark,
                    LastRunAt          = SYSDATETIME()
                WHERE TargetTable = @TargetName;
            ELSE
                INSERT INTO Config.ETL_Watermark (TargetTable, WatermarkColumn, LastWatermarkValue, LastRunAt)
                VALUES (@TargetName, @WatermarkColumn, @NewWatermark, SYSDATETIME());
        END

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