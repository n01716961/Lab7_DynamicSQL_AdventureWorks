CREATE SCHEMA Reporting AUTHORIZATION dbo;
GO
 
CREATE TABLE Reporting.ExecutionLog (
    LogID INT IDENTITY(1,1) PRIMARY KEY,
    ProcedureName NVARCHAR(100),
    ExecutedSQL NVARCHAR(MAX),
    ExecutionDate DATETIME DEFAULT GETDATE(),
    ErrorMessage NVARCHAR(4000)
);
GO
----task2
CREATE OR ALTER PROCEDURE Reporting.GetSalesByTerritory
    @Territory NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        t.Name AS Territory,
        COUNT(DISTINCT s.SalesOrderID) AS OrdersCount,
        SUM(s.SubTotal) AS TotalSales
    FROM Sales.SalesOrderHeader s
    INNER JOIN Sales.SalesTerritory t ON s.TerritoryID = t.TerritoryID
    WHERE t.Name = @Territory
    GROUP BY t.Name;
END;
GO
 
EXEC Reporting.GetSalesByTerritory @Territory = 'Northwest';

--task3
CREATE OR ALTER PROCEDURE Reporting.DynamicSalesReport
    @Territory NVARCHAR(50) = NULL,
    @SalesPerson NVARCHAR(100) = NULL,
    @StartDate DATE = NULL,
    @EndDate DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @SQL NVARCHAR(MAX) = N'
        SELECT t.Name AS Territory,
               p.FirstName + '' '' + p.LastName AS SalesPerson,
               SUM(s.SubTotal) AS TotalSales
        FROM Sales.SalesOrderHeader s
        INNER JOIN Sales.SalesTerritory t ON s.TerritoryID = t.TerritoryID
        INNER JOIN Sales.SalesPerson sp ON s.SalesPersonID = sp.BusinessEntityID
        INNER JOIN Person.Person p ON sp.BusinessEntityID = p.BusinessEntityID
        WHERE 1=1';
 
    IF @Territory IS NOT NULL SET @SQL += N' AND t.Name = @Territory';
    IF @SalesPerson IS NOT NULL SET @SQL += N' AND (p.FirstName + '' '' + p.LastName) = @SalesPerson';
    IF @StartDate IS NOT NULL SET @SQL += N' AND s.OrderDate >= @StartDate';
    IF @EndDate IS NOT NULL SET @SQL += N' AND s.OrderDate <= @EndDate';
 
    SET @SQL += N' GROUP BY t.Name, p.FirstName, p.LastName ORDER BY TotalSales DESC';
 
    BEGIN TRY
        EXEC sp_executesql
            @SQL,
            N'@Territory NVARCHAR(50), @SalesPerson NVARCHAR(100), @StartDate DATE, @EndDate DATE',
            @Territory, @SalesPerson, @StartDate, @EndDate;
    END TRY
    BEGIN CATCH
        INSERT INTO Reporting.ExecutionLog (ProcedureName, ExecutedSQL, ErrorMessage)
        VALUES ('Reporting.DynamicSalesReport', @SQL, ERROR_MESSAGE());
    END CATCH;
END;
GO
---task4
CREATE OR ALTER PROCEDURE Reporting.VulnerableProductSearch
    @Category NVARCHAR(100)
AS
BEGIN
    DECLARE @SQL NVARCHAR(MAX) = N'
        SELECT ProductID, Name FROM Production.Product
        WHERE Name LIKE ''%' + @Category + '%''';
    EXEC(@SQL);
END;
GO
 
CREATE OR ALTER PROCEDURE Reporting.SecureProductSearch
    @Category NVARCHAR(100)
AS
BEGIN
    DECLARE @SQL NVARCHAR(MAX) = N'
        SELECT ProductID, Name FROM Production.Product
        WHERE Name LIKE @Pattern';
    DECLARE @Pattern NVARCHAR(102) = N'%' + @Category + N'%';
    EXEC sp_executesql @SQL, N'@Pattern NVARCHAR(102)', @Pattern;
END;
GO
--task5
CREATE OR ALTER PROCEDURE Reporting.CheckInventoryLevel
    @ProductID INT,
    @Status NVARCHAR(20) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Qty INT;
    SELECT @Qty = SUM(Quantity) FROM Production.ProductInventory WHERE ProductID = @ProductID;
 
    IF @Qty IS NULL
        SET @Status = 'Unknown';
    ELSE IF @Qty < 50
        SET @Status = 'Low';
    ELSE
        SET @Status = 'Sufficient';
END;
GO
 
DECLARE @ProductStatus NVARCHAR(20);
EXEC Reporting.CheckInventoryLevel @ProductID = 776, @Status = @ProductStatus OUTPUT;
PRINT @ProductStatus;

--test
DECLARE @s NVARCHAR(20);

EXEC Reporting.CheckInventoryLevel @ProductID = 776, @Status = @s OUTPUT;
PRINT 'Product 776: ' + @s;

EXEC Reporting.CheckInventoryLevel @ProductID = 9999, @Status = @s OUTPUT;
PRINT 'Product 9999

---task6
CREATE OR ALTER PROCEDURE Reporting.SafeUpdateProductCost
    @ProductID INT,
    @NewListPrice MONEY
AS
BEGIN
    BEGIN TRAN;
    BEGIN TRY
        UPDATE Production.Product
        SET ListPrice = @NewListPrice
        WHERE ProductID = @ProductID;
 
        IF @@ROWCOUNT = 0
            THROW 51000, 'Product not found', 1;
 
        COMMIT TRAN;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        INSERT INTO Reporting.ExecutionLog (ProcedureName, ExecutedSQL, ErrorMessage)
        VALUES ('Reporting.SafeUpdateProductCost', 'UPDATE Production.Product...', ERROR_MESSAGE());
        THROW;
    END CATCH;
END;
GO

--test
EXEC Reporting.SafeUpdateProductCost 
    @ProductID = 776, 
    @NewListPrice = 250.00;


    --show output
    SELECT ProductID, Name, ListPrice
FROM Production.Product
WHERE ProductID = 776;
