USE Inspire11_Phase1;
GO

-- 1. Create Config schema (if it does not exist yet)
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'Config')
    EXEC(N'CREATE SCHEMA Config;');
GO

-- 2. Create Watermark tracking table (if it does not exist yet)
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

-- 3. Seed starting watermark from current Staging data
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

-- 4. Incremental Load Procedure (V1 - Hardcoded)
CREATE OR ALTER PROCEDURE Staging.usp_IncrementalLoad_Superstore
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ProcName      NVARCHAR(100) = N'Staging.usp_IncrementalLoad_Superstore';
    DECLARE @SourceName    NVARCHAR(100) = N'Landing.Superstore';
    DECLARE @TargetName    NVARCHAR(100) = N'Staging.Superstore';
    DECLARE @LastWatermark INT = 0;
    DECLARE @NewWatermark  INT = 0;
    DECLARE @RowsAffected  INT = 0;

    BEGIN TRY
        SELECT @LastWatermark = LastWatermarkValue
        FROM Config.ETL_Watermark
        WHERE TargetTable = @TargetName;

        SET @LastWatermark = ISNULL(@LastWatermark, 0);

        BEGIN TRANSACTION;

        INSERT INTO Staging.Superstore (
            Row_ID, Order_ID, Order_Date, Ship_Date, Ship_Mode,
            Customer_ID, Customer_Name, Segment, Country, City,
            State, Postal_Code, Region, Product_ID, Category,
            Sub_Category, Product_Name, Sales, Quantity, Discount, Profit
        )
        SELECT
            S.Row_ID, S.Order_ID, S.Order_Date, S.Ship_Date, S.Ship_Mode,
            S.Customer_ID, S.Customer_Name, S.Segment, S.Country, S.City,
            S.State, S.Postal_Code, S.Region, S.Product_ID, S.Category,
            S.Sub_Category, S.Product_Name, S.Sales, S.Quantity, S.Discount, S.Profit
        FROM Landing.Superstore AS S
        WHERE S.Row_ID > @LastWatermark
          AND NOT EXISTS (
              SELECT 1
              FROM Staging.Superstore AS T
              WHERE T.Row_ID = S.Row_ID
          );

        SET @RowsAffected = @@ROWCOUNT;

        SELECT @NewWatermark = ISNULL(MAX(Row_ID), @LastWatermark)
        FROM Landing.Superstore
        WHERE Row_ID > @LastWatermark;

        IF @NewWatermark > @LastWatermark
        BEGIN
            IF EXISTS (SELECT 1 FROM Config.ETL_Watermark WHERE TargetTable = @TargetName)
                UPDATE Config.ETL_Watermark
                SET LastWatermarkValue = @NewWatermark,
                    LastRunAt          = SYSDATETIME()
                WHERE TargetTable = @TargetName;
            ELSE
                INSERT INTO Config.ETL_Watermark (TargetTable, WatermarkColumn, LastWatermarkValue, LastRunAt)
                VALUES (@TargetName, N'Row_ID', @NewWatermark, SYSDATETIME());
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