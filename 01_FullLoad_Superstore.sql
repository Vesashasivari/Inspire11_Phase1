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

    DECLARE @SourceQuoted NVARCHAR(520) = QUOTENAME(@SourceSchema) + N'.' + QUOTENAME(@SourceTable);
    DECLARE @TargetQuoted NVARCHAR(520) = QUOTENAME(@TargetSchema) + N'.' + QUOTENAME(@TargetTable);
    DECLARE @SQL          NVARCHAR(MAX);

    IF @SourceQuoted IS NULL OR @TargetQuoted IS NULL
        THROW 50001, N'Source and target schema/table names cannot be NULL.', 1;

    SET @SQL =
        N'TRUNCATE TABLE ' + @TargetQuoted + N'; ' +
        N'INSERT INTO ' + @TargetQuoted +
        N' SELECT * FROM ' + @SourceQuoted + N';';

    EXEC sys.sp_executesql @SQL;
END;
GO