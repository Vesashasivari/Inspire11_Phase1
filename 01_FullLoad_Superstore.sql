USE Inspire11_Phase1;
GO

CREATE OR ALTER PROCEDURE Staging.usp_FullLoad_Superstore
AS
BEGIN
    SET NOCOUNT ON;

    -- 1. Wipe Staging clean so re-running never creates duplicate rows
    TRUNCATE TABLE Staging.Superstore;

    -- 2. Copy all rows fresh from Landing into Staging
    INSERT INTO Staging.Superstore
    SELECT *
    FROM Landing.Superstore;
END;
GO