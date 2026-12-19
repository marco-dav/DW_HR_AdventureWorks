USE AdventureWorks
GO

-------------------------------------------------------------------------------------------
/* Query para obtener los campos para la DIM_DATE */
-------------------------------------------------------------------------------------------
WITH d AS (
    SELECT CAST('2005-01-01' AS DATE) AS dt
    UNION ALL
    SELECT DATEADD(DAY, 1, dt) FROM d WHERE dt < '2014-12-31'
)
INSERT INTO Common.DimDate (
    DateKey,
    FullDateAlternateKey,
    DayNumberOfWeek,
    DayNameOfWeek,
    DayNumberOfMonth,
    DayNumberOfYear,
    WeekNumberOfYear,
    MonthName,
    MonthNumberOfYear,
    CalendarQuarter,
    CalendarYear,
    CalendarSemester,
    FiscalQuarter,
    FiscalYear,
    FiscalSemester
)
SELECT
    CAST(YEAR(dt) * 10000 + MONTH(dt) * 100 + DAY(dt) AS INT) AS DateKey,
    dt                                                        AS FullDateAlternateKey,
	CAST(DATEPART(WEEKDAY, dt) AS TINYINT)                    AS DayNumberOfWeek,
    CAST(FORMAT(dt, 'dddd', 'en-US') AS NVARCHAR(10) )        AS DayNameOfWeek,
    CAST(DAY(dt) AS TINYINT)                                  AS DayNumberOfMonth,
    CAST(DATEPART(DAYOFYEAR, dt) AS SMALLINT)                 AS DayNumberOfYear,
    CAST(DATEPART(ISO_WEEK, dt) AS TINYINT)                   AS WeekNumberOfYear,
    CAST(FORMAT(dt, 'MMMM', 'en-US') AS NVARCHAR(10))         AS MonthName,
    CAST(MONTH(dt) AS TINYINT)                                AS MonthNumberOfYear,
    CAST(DATEPART(QUARTER, dt) AS TINYINT)                    AS CalendarQuarter,
    CAST(YEAR(dt) AS SMALLINT)                                AS CalendarYear,
    CAST(IIF(MONTH(dt) <= 6, 1, 2) AS TINYINT)                AS CalendarSemester,
    CAST(((MONTH(dt) + 5) % 12) / 3 + 1 AS TINYINT)           AS FiscalQuarter,
    CAST(YEAR(dt) + IIF(MONTH(dt) >= 7, 1, 0) AS SMALLINT)    AS FiscalYear,
    CAST(IIF(((MONTH(dt) + 5) % 12) < 6, 1, 2) AS TINYINT)    AS FiscalSemester
FROM d
WHERE NOT EXISTS (
    SELECT 1
    FROM Common.DimDate AS existing
    WHERE existing.DateKey =
        YEAR(dt) * 10000 + MONTH(dt) * 100 + DAY(dt)
)
OPTION (MAXRECURSION 0);
GO

-------------------------------------------------------------------------------------------
/* Query para obtener los campos para la DIM_GEOGRAPHY */
-------------------------------------------------------------------------------------------
SELECT	DISTINCT
		CAST(A.City AS NVARCHAR(50))           AS City,
		CAST(SP.StateProvinceCode AS NCHAR(3)) AS StateProvinceCode,
		CAST(SP.Name AS NVARCHAR(50))          AS StateProvinceName,
		CAST(CR.CountryRegionCode AS NCHAR(3)) AS CountryRegionCode,
		CAST(CR.Name AS NVARCHAR(50))          AS CountryRegionName
FROM	Person.Address A
JOIN    Person.StateProvince SP ON A.StateProvinceID = SP.StateProvinceID
JOIN    Person.CountryRegion CR ON SP.CountryRegionCode = CR.CountryRegionCode

-------------------------------------------------------------------------------------------
/* Query para Insertar Filas Unknown en las Tablas DimDate y DimGeography */
-------------------------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM Common.DimDate WHERE DateKey = -1)
    INSERT INTO Common.DimDate
        (DateKey, FullDateAlternateKey, DayNumberOfWeek, DayNameOfWeek,
         DayNumberOfMonth, DayNumberOfYear, WeekNumberOfYear, MonthName,
         MonthNumberOfYear, CalendarQuarter, CalendarYear, CalendarSemester,
         FiscalQuarter, FiscalYear, FiscalSemester)
    VALUES
        (-1, '1900-01-01', 1, 'Unknown', 1, 1, 1, 'Unknown',
         1, 1, 1900, 1, 1, 1900, 1);

IF NOT EXISTS (SELECT 1 FROM Common.DimGeography WHERE GeographyKey = -1)
BEGIN
    SET IDENTITY_INSERT Common.DimGeography ON;

    INSERT INTO Common.DimGeography
        (GeographyKey, City, StateProvinceCode, StateProvinceName,
         CountryRegionCode, CountryRegionName)
    VALUES
        (-1, 'Unknown', 'N/A', 'Unknown', 'N/A', 'Unknown');

    SET IDENTITY_INSERT Common.DimGeography OFF;
END;

-------------------------------------------------------------------------------------------
/* Query para obtener los campos para la DIM_EMPLOYEE */
-------------------------------------------------------------------------------------------
SELECT	CAST(E.BusinessEntityID AS INT)                             AS BusinessEntityID,
		CAST(CONCAT(P.FirstName, ' ', P.LastName) AS NVARCHAR(101)) AS FullName,
		CAST(P.PersonType AS NCHAR(2))                              AS PersonType,
		CAST(ISNULL(E.OrganizationLevel, 0) AS SMALLINT)            AS OrganizationLevel,
		CAST(E.JobTitle AS NVARCHAR(50))                            AS JobTitle,
		CAST(DATEDIFF(YEAR, E.BirthDate, GETDATE())
            - CASE
                WHEN DATEADD(YEAR, DATEDIFF(YEAR, E.BirthDate, GETDATE()), E.BirthDate) > GETDATE()
                THEN 1
                ELSE 0
              END AS INT)                                           AS Age,
		CAST(E.MaritalStatus AS NCHAR(1))                           AS MaritalStatus,
		CAST(E.Gender AS NCHAR(1))                                  AS Gender,
		CAST(YEAR(E.HireDate)*10000 + MONTH(E.HireDate)*100 + DAY(E.HireDate) AS INT) AS HireDateKey,
		CAST(E.SalariedFlag AS BIT)                                 AS SalariedFlag,
		CAST(E.VacationHours AS SMALLINT)                           AS VacationHours,
		CAST(E.CurrentFlag AS BIT)                                  AS CurrentFlag,
		CAST(RTRIM(AD.City) AS NVARCHAR(50))                               AS City,
		CAST(RTRIM(SP.StateProvinceCode) AS NVARCHAR(3))                      AS StateProvinceCode,
		CAST(RTRIM(SP.CountryRegionCode) AS NVARCHAR(3))                   AS CountryRegionCode
FROM	HumanResources.Employee E INNER JOIN Person.Person P
ON		E.BusinessEntityID = P.BusinessEntityID LEFT JOIN Person.BusinessEntityAddress EA
ON      E.BusinessEntityID = EA.BusinessEntityID LEFT JOIN Person.Address AD
ON      EA.AddressID = AD.AddressID LEFT JOIN Person.StateProvince SP
ON      AD.StateProvinceID = SP.StateProvinceID
-- where AD.City = 'Newport Hills'
-- ORDER BY E.BusinessEntityID ASC

-------------------------------------------------------------------------------------------
/* Query para obtener los campos para la DIM_SHIFT */
-------------------------------------------------------------------------------------------
SELECT	CAST(ShiftID AS TINYINT)   AS ShiftID,
        CAST(Name AS NVARCHAR(50)) AS ShiftName,
		CAST(StartTime AS TIME)    AS StartTime,
		CAST(EndTime AS TIME)      AS EndTime
FROM	[HumanResources].[Shift]
ORDER BY ShiftID

-------------------------------------------------------------------------------------------
/* Query para obtener los campos para la DIM_Department */
-------------------------------------------------------------------------------------------
SELECT	CAST(DepartmentID AS SMALLINT)  AS DepartmentID,
        CAST(Name AS NVARCHAR(50))      AS DepartmentName,
		CAST(GroupName AS NVARCHAR(50)) AS GroupName
FROM	[HumanResources].[Department]

-------------------------------------------------------------------------------------------
/* Query para obtener los campos para la FACT_HEADCOUNT_MONTHLY */
-------------------------------------------------------------------------------------------
WITH meses AS (
	SELECT CAST('2005-01-31' AS DATE) AS FinMes
	UNION ALL
	SELECT EOMONTH(DATEADD(MONTH, 1, FinMes))
	FROM meses WHERE FinMes < '2014-12-31'
)
SELECT	CAST(YEAR(M.FinMes)*10000 + MONTH(M.FinMes)*100 + DAY(M.FinMes) AS INT) AS DateKey,
		CAST(E.BusinessEntityID AS INT) AS BusinessEntityID,
		CAST(H.DepartmentID AS INT) AS DepartmentID,
		CAST(H.ShiftID AS INT) AS ShiftID,
		CAST(1 AS TINYINT) AS Headcount,
		CAST(DATEDIFF(MONTH, E.HireDate, M.FinMes) AS INT) AS TenureMonths
FROM	meses M JOIN [HumanResources].[Employee] E
ON		E.HireDate <= M.FinMes JOIN [HumanResources].[EmployeeDepartmentHistory] H
ON		H.BusinessEntityID = E.BusinessEntityID
		AND H.StartDate <= M.FinMes
		AND (H.EndDate IS NULL OR H.EndDate > M.FinMes)
OPTION (MAXRECURSION 0);

-------------------------------------------------------------------------------------------
/* Query para obtener los campos para la FACT_COMPENSATION  */
-------------------------------------------------------------------------------------------
WITH H AS (
	SELECT	YEAR(RateChangeDate)*10000 + MONTH(RateChangeDate)*100 + DAY(RateChangeDate) AS DateKey,
			BusinessEntityID,
			PayFrequency,
			CAST(Rate AS DECIMAL(10, 4)) AS Rate,
			CAST(LAG(Rate) OVER (PARTITION BY BusinessEntityID
								 ORDER BY RateChangeDate) AS DECIMAL(10, 4)) AS PreviousRate
	FROM	[HumanResources].[EmployeePayHistory]
)
SELECT	CAST(DateKey AS INT) AS DateKey,
		CAST(BusinessEntityID AS INT) AS BusinessEntityID,
		CAST(PayFrequency AS TINYINT) AS PayFrequency,
		Rate,
		PreviousRate,
		CAST((Rate - PreviousRate) / NULLIF(PreviousRate, 0) * 100 AS DECIMAL(9, 2)) AS ChangePct
FROM	H;