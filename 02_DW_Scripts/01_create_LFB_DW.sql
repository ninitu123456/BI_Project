/* =====================================================================
   LFB_DW – Tạo Data Warehouse (Star Schema, Fact Constellation)
   Đồ án MSIS4263 – London Fire Brigade 2023–2025
   Chạy lại được nhiều lần: script tự xóa bảng cũ trước khi tạo
   ===================================================================== */
USE master;
GO
IF DB_ID(N'LFB_DW') IS NULL
    CREATE DATABASE LFB_DW;
GO
ALTER DATABASE LFB_DW SET RECOVERY SIMPLE;
GO
USE LFB_DW;
GO
SET LANGUAGE us_english;   -- DATENAME trả tên ngày/tháng tiếng Anh
GO

/* ---------- 0. Xóa bảng cũ: fact trước, dimension sau (vì khóa ngoại) ---------- */
DROP TABLE IF EXISTS dbo.Fact_Mobilisation;
DROP TABLE IF EXISTS dbo.Fact_Incident;
DROP TABLE IF EXISTS dbo.Dim_Date;
DROP TABLE IF EXISTS dbo.Dim_Hour;
DROP TABLE IF EXISTS dbo.Dim_Location;
DROP TABLE IF EXISTS dbo.Dim_IncidentType;
DROP TABLE IF EXISTS dbo.Dim_Property;
DROP TABLE IF EXISTS dbo.Dim_Station;
DROP TABLE IF EXISTS dbo.Dim_DelayCode;
DROP TABLE IF EXISTS dbo.Dim_MobilisationType;
GO

/* =====================================================================
   1. DIMENSIONS
   ===================================================================== */

-- 1.1 Dim_Date: smart key yyyymmdd, sinh bằng script
CREATE TABLE dbo.Dim_Date (
    DateKey        INT          NOT NULL CONSTRAINT PK_Dim_Date PRIMARY KEY,
    FullDate       DATE         NOT NULL,
    DayOfMonth     TINYINT      NOT NULL,
    DayOfWeekNum   TINYINT      NOT NULL,   -- 1 = Monday ... 7 = Sunday
    DayName        NVARCHAR(10) NOT NULL,
    IsWeekend      BIT          NOT NULL,
    MonthNum       TINYINT      NOT NULL,
    MonthName      NVARCHAR(10) NOT NULL,
    YearMonth      INT          NOT NULL,   -- 202301 (khóa duy nhất cho level Month)
    YearMonthName  NVARCHAR(10) NOT NULL,   -- 'Jan 2023'
    QuarterNum     TINYINT      NOT NULL,
    YearQuarter    NVARCHAR(7)  NOT NULL,   -- '2023-Q1'
    CalendarYear   SMALLINT     NOT NULL
);

-- 1.2 Dim_Hour: key = giờ 0–23, sinh bằng script
CREATE TABLE dbo.Dim_Hour (
    HourKey        INT          NOT NULL CONSTRAINT PK_Dim_Hour PRIMARY KEY,
    HourLabel      NVARCHAR(15) NOT NULL,   -- '08:00-08:59'
    TimeBand       NVARCHAR(20) NOT NULL,   -- Night / Morning / Afternoon / Evening
    TimeBandOrder  TINYINT      NOT NULL    -- dùng để sắp xếp TimeBand đúng thứ tự
);

-- 1.3 Dim_Location: Borough -> Ward (D9, D10)
CREATE TABLE dbo.Dim_Location (
    LocationKey    INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Dim_Location PRIMARY KEY,
    WardCode       NVARCHAR(20)  NOT NULL,  -- business key; 'UNK-<BoroughCode>' nếu thiếu ward
    WardName       NVARCHAR(100) NOT NULL,
    BoroughCode    NVARCHAR(9)   NOT NULL,
    BoroughName    NVARCHAR(50)  NOT NULL,
    CONSTRAINT UQ_Dim_Location_WardCode UNIQUE (WardCode)
);

-- 1.4 Dim_IncidentType: IncidentGroup -> StopCode -> SpecialServiceType
CREATE TABLE dbo.Dim_IncidentType (
    IncidentTypeKey      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Dim_IncidentType PRIMARY KEY,
    IncidentGroup        NVARCHAR(50)  NOT NULL,
    StopCodeDescription  NVARCHAR(100) NOT NULL,
    SpecialServiceType   NVARCHAR(100) NOT NULL,  -- 'Not applicable' nếu không phải Special Service
    CONSTRAINT UQ_Dim_IncidentType UNIQUE (IncidentGroup, StopCodeDescription, SpecialServiceType)
);

-- 1.5 Dim_Property: PropertyCategory -> PropertyType
CREATE TABLE dbo.Dim_Property (
    PropertyKey       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Dim_Property PRIMARY KEY,
    PropertyCategory  NVARCHAR(50)  NOT NULL,
    PropertyType      NVARCHAR(150) NOT NULL,
    CONSTRAINT UQ_Dim_Property UNIQUE (PropertyCategory, PropertyType)
);

-- 1.6 Dim_Station: role-playing (StationGround / DeployedFrom) (D13)
CREATE TABLE dbo.Dim_Station (
    StationKey    INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Dim_Station PRIMARY KEY,
    StationCode   NVARCHAR(10) NOT NULL,
    StationName   NVARCHAR(50) NOT NULL,
    StationType   NVARCHAR(10) NOT NULL,   -- 'LFB' / 'External'
    CONSTRAINT UQ_Dim_Station_Code UNIQUE (StationCode)
);

-- 1.7 Dim_DelayCode (D11)
CREATE TABLE dbo.Dim_DelayCode (
    DelayCodeKey      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Dim_DelayCode PRIMARY KEY,
    DelayCodeId       INT           NOT NULL,  -- 0 = 'No code required' (gán trong SSIS)
    DelayDescription  NVARCHAR(100) NOT NULL,
    IsDelayed         BIT           NOT NULL,  -- 0: No code required / Not held up
    CONSTRAINT UQ_Dim_DelayCode UNIQUE (DelayCodeId)
);

-- 1.8 Dim_MobilisationType: junk dimension
CREATE TABLE dbo.Dim_MobilisationType (
    MobilisationTypeKey   INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Dim_MobilisationType PRIMARY KEY,
    PumpOrder             TINYINT      NOT NULL,  -- 1..11 (0 = Unknown)
    PumpOrderGroup        NVARCHAR(10) NOT NULL,  -- '1st' / '2nd' / '3rd+'
    DeployedFromLocation  NVARCHAR(30) NOT NULL,  -- 'Home Station' / 'Other Station' / 'Unknown'
    CONSTRAINT UQ_Dim_MobilisationType UNIQUE (PumpOrder, DeployedFromLocation)
);
GO

/* =====================================================================
   2. UNKNOWN MEMBERS (key = -1)
   ===================================================================== */
INSERT dbo.Dim_Date VALUES
 (-1, '1900-01-01', 0, 0, N'Unknown', 0, 0, N'Unknown', 0, N'Unknown', 0, N'Unknown', 0);

INSERT dbo.Dim_Hour VALUES (-1, N'Unknown', N'Unknown', 0);

SET IDENTITY_INSERT dbo.Dim_Location ON;
INSERT dbo.Dim_Location (LocationKey, WardCode, WardName, BoroughCode, BoroughName)
VALUES (-1, N'UNKNOWN', N'Unknown', N'UNKNOWN', N'Unknown');
SET IDENTITY_INSERT dbo.Dim_Location OFF;

SET IDENTITY_INSERT dbo.Dim_IncidentType ON;
INSERT dbo.Dim_IncidentType (IncidentTypeKey, IncidentGroup, StopCodeDescription, SpecialServiceType)
VALUES (-1, N'Unknown', N'Unknown', N'Unknown');
SET IDENTITY_INSERT dbo.Dim_IncidentType OFF;

SET IDENTITY_INSERT dbo.Dim_Property ON;
INSERT dbo.Dim_Property (PropertyKey, PropertyCategory, PropertyType)
VALUES (-1, N'Unknown', N'Unknown');
SET IDENTITY_INSERT dbo.Dim_Property OFF;

SET IDENTITY_INSERT dbo.Dim_Station ON;
INSERT dbo.Dim_Station (StationKey, StationCode, StationName, StationType)
VALUES (-1, N'UNKNOWN', N'Unknown', N'Unknown');
SET IDENTITY_INSERT dbo.Dim_Station OFF;

SET IDENTITY_INSERT dbo.Dim_DelayCode ON;
INSERT dbo.Dim_DelayCode (DelayCodeKey, DelayCodeId, DelayDescription, IsDelayed)
VALUES (-1, -1, N'Unknown', 0);
SET IDENTITY_INSERT dbo.Dim_DelayCode OFF;

SET IDENTITY_INSERT dbo.Dim_MobilisationType ON;
INSERT dbo.Dim_MobilisationType (MobilisationTypeKey, PumpOrder, PumpOrderGroup, DeployedFromLocation)
VALUES (-1, 0, N'Unknown', N'Unknown');
SET IDENTITY_INSERT dbo.Dim_MobilisationType OFF;
GO

/* =====================================================================
   3. SINH DỮ LIỆU Dim_Date (01/01/2023 – 31/12/2025) và Dim_Hour
   ===================================================================== */
DECLARE @d DATE = '2023-01-01';
WHILE @d <= '2025-12-31'
BEGIN
    -- 01/01/1900 là thứ Hai → (số ngày chênh lệch % 7): 0 = Mon ... 6 = Sun
    DECLARE @dow INT = DATEDIFF(DAY, '19000101', @d) % 7;
    INSERT dbo.Dim_Date (DateKey, FullDate, DayOfMonth, DayOfWeekNum, DayName, IsWeekend,
                         MonthNum, MonthName, YearMonth, YearMonthName,
                         QuarterNum, YearQuarter, CalendarYear)
    VALUES (
        YEAR(@d) * 10000 + MONTH(@d) * 100 + DAY(@d),
        @d,
        DAY(@d),
        @dow + 1,
        DATENAME(WEEKDAY, @d),
        CASE WHEN @dow >= 5 THEN 1 ELSE 0 END,
        MONTH(@d),
        DATENAME(MONTH, @d),
        YEAR(@d) * 100 + MONTH(@d),
        LEFT(DATENAME(MONTH, @d), 3) + N' ' + CAST(YEAR(@d) AS NVARCHAR(4)),
        DATEPART(QUARTER, @d),
        CAST(YEAR(@d) AS NVARCHAR(4)) + N'-Q' + CAST(DATEPART(QUARTER, @d) AS NVARCHAR(1)),
        YEAR(@d)
    );
    SET @d = DATEADD(DAY, 1, @d);
END;

DECLARE @h INT = 0;
WHILE @h < 24
BEGIN
    INSERT dbo.Dim_Hour (HourKey, HourLabel, TimeBand, TimeBandOrder)
    VALUES (
        @h,
        RIGHT('0' + CAST(@h AS VARCHAR(2)), 2) + ':00-' + RIGHT('0' + CAST(@h AS VARCHAR(2)), 2) + ':59',
        CASE WHEN @h < 6  THEN N'Night (00-05)'
             WHEN @h < 12 THEN N'Morning (06-11)'
             WHEN @h < 18 THEN N'Afternoon (12-17)'
             ELSE              N'Evening (18-23)' END,
        CASE WHEN @h < 6 THEN 1 WHEN @h < 12 THEN 2 WHEN @h < 18 THEN 3 ELSE 4 END
    );
    SET @h += 1;
END;
GO

/* =====================================================================
   4. FACTS
   ===================================================================== */

-- 4.1 Fact_Incident – grain: 1 dòng = 1 sự cố
CREATE TABLE dbo.Fact_Incident (
    IncidentNumber                 NVARCHAR(20)  NOT NULL CONSTRAINT PK_Fact_Incident PRIMARY KEY,
    DateKey                        INT NOT NULL CONSTRAINT FK_FI_Date         REFERENCES dbo.Dim_Date(DateKey),
    HourKey                        INT NOT NULL CONSTRAINT FK_FI_Hour         REFERENCES dbo.Dim_Hour(HourKey),
    LocationKey                    INT NOT NULL CONSTRAINT FK_FI_Location     REFERENCES dbo.Dim_Location(LocationKey),
    IncidentTypeKey                INT NOT NULL CONSTRAINT FK_FI_IncidentType REFERENCES dbo.Dim_IncidentType(IncidentTypeKey),
    PropertyKey                    INT NOT NULL CONSTRAINT FK_FI_Property     REFERENCES dbo.Dim_Property(PropertyKey),
    StationGroundKey               INT NOT NULL CONSTRAINT FK_FI_StationGround REFERENCES dbo.Dim_Station(StationKey),
    -- Measures cộng được
    IncidentCount                  INT NOT NULL CONSTRAINT DF_FI_IncidentCount DEFAULT (1),
    NumCalls                       INT NULL,
    NumPumpsAttending              INT NULL,
    NumStationsWithPumpsAttending  INT NULL,
    PumpMinutesRounded             INT NULL,
    NotionalCost                   DECIMAL(12,2) NULL,
    -- Measures không cộng được (tính trung bình trong cube)
    FirstPumpAttendanceSec         INT NULL,
    SecondPumpAttendanceSec        INT NULL
);

-- 4.2 Fact_Mobilisation – grain: 1 dòng = 1 xe được điều tới 1 sự cố
CREATE TABLE dbo.Fact_Mobilisation (
    ResourceMobilisationId   BIGINT       NOT NULL CONSTRAINT PK_Fact_Mobilisation PRIMARY KEY,
    IncidentNumber           NVARCHAR(20) NOT NULL,   -- degenerate dimension
    ResourceCode             NVARCHAR(10) NOT NULL,   -- degenerate dimension (D2)
    DateKey                  INT NOT NULL CONSTRAINT FK_FM_Date            REFERENCES dbo.Dim_Date(DateKey),
    HourKey                  INT NOT NULL CONSTRAINT FK_FM_Hour            REFERENCES dbo.Dim_Hour(HourKey),
    LocationKey              INT NOT NULL CONSTRAINT FK_FM_Location        REFERENCES dbo.Dim_Location(LocationKey),
    IncidentTypeKey          INT NOT NULL CONSTRAINT FK_FM_IncidentType    REFERENCES dbo.Dim_IncidentType(IncidentTypeKey),
    PropertyKey              INT NOT NULL CONSTRAINT FK_FM_Property        REFERENCES dbo.Dim_Property(PropertyKey),
    DeployedFromStationKey   INT NOT NULL CONSTRAINT FK_FM_DeployedStation REFERENCES dbo.Dim_Station(StationKey),
    StationGroundKey         INT NOT NULL CONSTRAINT FK_FM_StationGround   REFERENCES dbo.Dim_Station(StationKey),
    DelayCodeKey             INT NOT NULL CONSTRAINT FK_FM_DelayCode       REFERENCES dbo.Dim_DelayCode(DelayCodeKey),
    MobilisationTypeKey      INT NOT NULL CONSTRAINT FK_FM_MobType         REFERENCES dbo.Dim_MobilisationType(MobilisationTypeKey),
    -- Measures
    MobilisationCount        INT NOT NULL CONSTRAINT DF_FM_MobCount DEFAULT (1),
    TurnoutTimeSec           INT NULL,
    TravelTimeSec            INT NULL,
    AttendanceTimeSec        INT NULL,
    OnSceneMinutes           DECIMAL(8,2) NULL
);
GO

PRINT N'LFB_DW đã được tạo thành công.';