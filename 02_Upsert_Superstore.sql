USE Inspire11_Phase1;
GO

CREATE OR ALTER PROCEDURE Staging.usp_Upsert_Superstore
AS
BEGIN
    SET NOCOUNT ON;

    -- 1. UPDATE existing rows where at least one column changed
    -- (EXISTS ... EXCEPT handles NULL-to-value changes accurately too)
    UPDATE T
    SET
        T.Order_ID      = S.Order_ID,
        T.Order_Date    = S.Order_Date,
        T.Ship_Date     = S.Ship_Date,
        T.Ship_Mode     = S.Ship_Mode,
        T.Customer_ID   = S.Customer_ID,
        T.Customer_Name = S.Customer_Name,
        T.Segment       = S.Segment,
        T.Country       = S.Country,
        T.City          = S.City,
        T.State         = S.State,
        T.Postal_Code   = S.Postal_Code,
        T.Region        = S.Region,
        T.Product_ID    = S.Product_ID,
        T.Category      = S.Category,
        T.Sub_Category  = S.Sub_Category,
        T.Product_Name  = S.Product_Name,
        T.Sales         = S.Sales,
        T.Quantity      = S.Quantity,
        T.Discount      = S.Discount,
        T.Profit        = S.Profit
    FROM Staging.Superstore AS T
    INNER JOIN Landing.Superstore AS S
        ON T.Row_ID = S.Row_ID
    WHERE EXISTS (
        SELECT
            S.Order_ID, S.Order_Date, S.Ship_Date, S.Ship_Mode,
            S.Customer_ID, S.Customer_Name, S.Segment, S.Country,
            S.City, S.State, S.Postal_Code, S.Region,
            S.Product_ID, S.Category, S.Sub_Category, S.Product_Name,
            S.Sales, S.Quantity, S.Discount, S.Profit
        EXCEPT
        SELECT
            T.Order_ID, T.Order_Date, T.Ship_Date, T.Ship_Mode,
            T.Customer_ID, T.Customer_Name, T.Segment, T.Country,
            T.City, T.State, T.Postal_Code, T.Region,
            T.Product_ID, T.Category, T.Sub_Category, T.Product_Name,
            T.Sales, T.Quantity, T.Discount, T.Profit
    );

    -- 2. INSERT new rows that do not exist yet in Staging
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
    LEFT JOIN Staging.Superstore AS T
        ON S.Row_ID = T.Row_ID
    WHERE T.Row_ID IS NULL;
END;
GO
