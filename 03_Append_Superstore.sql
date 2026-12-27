USE Inspire11_Phase1;
GO

CREATE OR ALTER PROCEDURE Staging.usp_Append_Superstore
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO Staging.Superstore
    SELECT *
    FROM Landing.Superstore;
END;
GO