USE Inspire11_Phase1;
GO

CREATE OR ALTER PROCEDURE Staging.usp_Append_Superstore
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ProcName     NVARCHAR(100) = LEFT(
                                COALESCE(
                                    OBJECT_SCHEMA_NAME(@@PROCID) + N'.' + OBJECT_NAME(@@PROCID),
                                    N'Staging.usp_Append_Superstore'
                                ), 100);
    DECLARE @SourceName   NVARCHAR(100) = N'Landing.Superstore';
    DECLARE @TargetName   NVARCHAR(100) = N'Staging.Superstore';
    DECLARE @RowsAffected INT = 0;

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO Staging.Superstore (
            Row_ID, Order_ID, Order_Date, Ship_Date, Ship_Mode,
            Customer_ID, Customer_Name, Segment, Country, City,
            State, Postal_Code, Region, Product_ID, Category,
            Sub_Category, Product_Name, Sales, Quantity, Discount, Profit
        )
        SELECT
            Row_ID, Order_ID, Order_Date, Ship_Date, Ship_Mode,
            Customer_ID, Customer_Name, Segment, Country, City,
            State, Postal_Code, Region, Product_ID, Category,
            Sub_Category, Product_Name, Sales, Quantity, Discount, Profit
        FROM Landing.Superstore;

        SET @RowsAffected = @@ROWCOUNT;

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