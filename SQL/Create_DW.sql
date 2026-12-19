USE master
GO

CREATE DATABASE [DW_AdventureWorks]
ON PRIMARY (
	NAME = 'DW_AdventureWorks_Data',
	FILENAME = 'C:\BI_AdventureWorks\DATABASES\OLAP\DATA\Data\DW_AdventureWorks_Data.mdf',
	SIZE = 100MB,
	MAXSIZE = 500MB,
	FILEGROWTH = 10MB
)
LOG ON (
	NAME = 'DW_AdventureWorks_Log',
	FILENAME = 'C:\BI_AdventureWorks\DATABASES\OLAP\DATA\Logs\DW_AdventureWorks_Log.ldf',
	SIZE = 50MB,
	MAXSIZE = 300MB,
	FILEGROWTH = 5MB
);
GO

USE [DW_AdventureWorks]
GO

/* CREATE SCHEMAS */
CREATE SCHEMA Common;
GO

CREATE SCHEMA HR;
GO

SELECT * FROM sys.schemas

/* CREATE TABLES */
----------------------------------------------------------------------------------------
    -- SHARED TABLES
----------------------------------------------------------------------------------------
-- CREAR TABLA DimDate --
CREATE TABLE Common.DimDate (
    DateKey              INT          NOT NULL,
    FullDateAlternateKey DATE         NOT NULL,
    DayNumberOfWeek      TINYINT      NOT NULL,
    DayNameOfWeek        NVARCHAR(10) NOT NULL,
    DayNumberOfMonth     TINYINT      NOT NULL,
    DayNumberOfYear      SMALLINT     NOT NULL,
    WeekNumberOfYear     TINYINT      NOT NULL,
    MonthName            NVARCHAR(10) NOT NULL,
    MonthNumberOfYear    TINYINT      NOT NULL,
    CalendarQuarter      TINYINT      NOT NULL,
    CalendarYear         SMALLINT     NOT NULL,
    CalendarSemester     TINYINT      NOT NULL,
    FiscalQuarter        TINYINT      NOT NULL,
    FiscalYear           SMALLINT     NOT NULL,
    FiscalSemester       TINYINT      NOT NULL,

    CONSTRAINT PK_DimDate PRIMARY KEY (DateKey),
    CONSTRAINT UQ_DimDate_FullDate UNIQUE (FullDateAlternateKey)
);

SELECT * FROM Common.DimDate

-- CREAR TABLA DimGeography --
CREATE TABLE Common.DimGeography (
    GeographyKey      INT IDENTITY(1,1) NOT NULL ,
    City              NVARCHAR(50)      NOT NULL,
    StateProvinceCode NCHAR(3)          NOT NULL,
    StateProvinceName NVARCHAR(50)      NOT NULL,
    CountryRegionCode NVARCHAR(3)       NOT NULL,
    CountryRegionName NVARCHAR(50)      NOT NULL,

    CONSTRAINT PK_DimGeography PRIMARY KEY (GeographyKey),
    CONSTRAINT UQ_DimGeography_BK UNIQUE (City, StateProvinceCode, CountryRegionCode)
);

SELECT * FROM Common.DimGeography

----------------------------------------------------------------------------------------
    -- HR TABLES
----------------------------------------------------------------------------------------
/* TABLAS DIMENSIONALES */
-- CREAR TABLA DimShift --
CREATE TABLE HR.DimShift (
    ShiftKey  INT IDENTITY(1,1) NOT NULL,
    ShiftID   TINYINT           NOT NULL,
    ShiftName NVARCHAR(50)      NOT NULL,
    StartTime TIME              NOT NULL ,
    EndTime   TIME              NOT NULL,

    CONSTRAINT PK_DimShift PRIMARY KEY (ShiftKey),
    CONSTRAINT UQ_DimShift_ShiftID UNIQUE (ShiftID)
);

SELECT * FROM HR.DimShift

-- CREAR TABLA DimDepartment --
CREATE TABLE HR.DimDepartment (
    DepartmentKey  INT IDENTITY(1,1) NOT NULL,
    DepartmentID   SMALLINT          NOT NULL,
    DepartmentName NVARCHAR(50)      NOT NULL,
    GroupName      NVARCHAR(50)      NOT NULL,

    CONSTRAINT PK_DimDepartment PRIMARY KEY (DepartmentKey),
    CONSTRAINT UQ_DimDepartment_DepartmentID UNIQUE (DepartmentID)
);

SELECT * FROM HR.DimDepartment

-- CREAR TABLA DimEmployee --
CREATE TABLE HR.DimEmployee (
    EmployeeKey       INT IDENTITY(1,1) NOT NULL,
    BusinessEntityID  INT               NOT NULL,
    FullName          NVARCHAR(101)     NOT NULL,
    PersonType        NCHAR(2)          NOT NULL,
    OrganizationLevel SMALLINT          NULL,
    JobTitle          NVARCHAR(50)      NOT NULL,
    Age               INT               NOT NULL,
    MaritalStatus     NCHAR(1)          NOT NULL,
    Gender            NCHAR(1)          NOT NULL,
    HireDateKey       INT               NOT NULL,
    SalariedFlag      BIT               NOT NULL,
    VacationHours     SMALLINT          NOT NULL,
    CurrentFlag       BIT               NOT NULL,
    GeographyKey      INT               NOT NULL,

    CONSTRAINT PK_DimEmployee PRIMARY KEY (EmployeeKey),
    CONSTRAINT UQ_DimEmployee_BusinessEntityID UNIQUE (BusinessEntityID),
    CONSTRAINT FK_DimEmployee_DimGeography FOREIGN KEY (GeographyKey)
        REFERENCES Common.DimGeography (GeographyKey),
    CONSTRAINT FK_DimEmployee_DimDate FOREIGN KEY (HireDateKey)
        REFERENCES Common.DimDate (DateKey)
);

SELECT * FROM HR.DimEmployee

/* TABLAS DE HECHOS */
-- CREAR TABLA FactHeadcountMonthly --
CREATE TABLE HR.FactHeadcountMonthly (
    DateKey       INT     NOT NULL,
    EmployeeKey   INT     NOT NULL,
    DepartmentKey INT     NOT NULL,
    ShiftKey      INT     NOT NULL,
    Headcount     TINYINT NOT NULL DEFAULT 1,
    TenureMonths  INT     NOT NULL,

    CONSTRAINT PK_FactHeadcountMonthly PRIMARY KEY (DateKey, EmployeeKey),
    CONSTRAINT FK_FactHeadcountMonthly_DimDate FOREIGN KEY (DateKey)
        REFERENCES Common.DimDate (DateKey),
    CONSTRAINT FK_FactHeadcountMonthly_DimEmployee FOREIGN KEY (EmployeeKey)
        REFERENCES HR.DimEmployee (EmployeeKey),
    CONSTRAINT FK_FactHeadcountMonthly_DimDepartment FOREIGN KEY (DepartmentKey)
        REFERENCES HR.DimDepartment (DepartmentKey),
    CONSTRAINT FK_FactHeadcountMonthly_DimShift FOREIGN KEY (ShiftKey)
        REFERENCES HR.DimShift (ShiftKey)
);

SELECT * FROM HR.FactHeadcountMonthly

-- CREAR TABLA FactCompensation	--
CREATE TABLE HR.FactCompensation (
    DateKey       INT            NOT NULL,
    EmployeeKey   INT            NOT NULL,
    PayFrequency  TINYINT        NOT NULL,
    Rate          DECIMAL(10, 4) NOT NULL,
    PreviousRate  DECIMAL(10, 4) NULL,
    ChangePct     DECIMAL(9, 2)  NULL,

    CONSTRAINT PK_FactCompensation PRIMARY KEY (DateKey, EmployeeKey),
    CONSTRAINT FK_FactCompensation_DimDate FOREIGN KEY (DateKey)
        REFERENCES Common.DimDate (DateKey),
    CONSTRAINT FK_FactCompensation_DimEmployee FOREIGN KEY (EmployeeKey)
        REFERENCES HR.DimEmployee (EmployeeKey)
);

SELECT * FROM HR.FactCompensation