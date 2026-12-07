/* =====================================================================
   LFB_Staging – vùng chứa dữ liệu thô (D23)
   Mọi cột NVARCHAR: staging không ép kiểu, chỉ nhận dữ liệu như nguồn
   ===================================================================== */
USE master;
GO
IF DB_ID(N'LFB_Staging') IS NULL
    CREATE DATABASE LFB_Staging;
GO
ALTER DATABASE LFB_Staging SET RECOVERY SIMPLE;
GO
USE LFB_Staging;
GO

DROP TABLE IF EXISTS dbo.stg_Incident;
DROP TABLE IF EXISTS dbo.stg_Mobilisation;
GO

-- 39 cột nguồn (giữ nguyên tên, riêng "Notional Cost (£)" đổi thành NotionalCost) + 2 cột audit
CREATE TABLE dbo.stg_Incident (
    IncidentNumber                          NVARCHAR(255) NULL,
    DateOfCall                              NVARCHAR(255) NULL,
    CalYear                                 NVARCHAR(255) NULL,
    TimeOfCall                              NVARCHAR(255) NULL,
    HourOfCall                              NVARCHAR(255) NULL,
    IncidentGroup                           NVARCHAR(255) NULL,
    StopCodeDescription                     NVARCHAR(255) NULL,
    SpecialServiceType                      NVARCHAR(255) NULL,
    PropertyCategory                        NVARCHAR(255) NULL,
    PropertyType                            NVARCHAR(255) NULL,
    AddressQualifier                        NVARCHAR(255) NULL,
    Postcode_full                           NVARCHAR(255) NULL,
    Postcode_district                       NVARCHAR(255) NULL,
    UPRN                                    NVARCHAR(255) NULL,
    USRN                                    NVARCHAR(255) NULL,
    IncGeo_BoroughCode                      NVARCHAR(255) NULL,
    IncGeo_BoroughName                      NVARCHAR(255) NULL,
    ProperCase                              NVARCHAR(255) NULL,
    IncGeo_WardCode                         NVARCHAR(255) NULL,
    IncGeo_WardName                         NVARCHAR(255) NULL,
    IncGeo_WardNameNew                      NVARCHAR(255) NULL,
    Easting_m                               NVARCHAR(255) NULL,
    Northing_m                              NVARCHAR(255) NULL,
    Easting_rounded                         NVARCHAR(255) NULL,
    Northing_rounded                        NVARCHAR(255) NULL,
    Latitude                                NVARCHAR(255) NULL,
    Longitude                               NVARCHAR(255) NULL,
    FRS                                     NVARCHAR(255) NULL,
    IncidentStationGround                   NVARCHAR(255) NULL,
    FirstPumpArriving_AttendanceTime        NVARCHAR(255) NULL,
    FirstPumpArriving_DeployedFromStation   NVARCHAR(255) NULL,
    SecondPumpArriving_AttendanceTime       NVARCHAR(255) NULL,
    SecondPumpArriving_DeployedFromStation  NVARCHAR(255) NULL,
    NumStationsWithPumpsAttending           NVARCHAR(255) NULL,
    NumPumpsAttending                       NVARCHAR(255) NULL,
    PumpCount                               NVARCHAR(255) NULL,
    PumpMinutesRounded                      NVARCHAR(255) NULL,
    NotionalCost                            NVARCHAR(255) NULL,
    NumCalls                                NVARCHAR(255) NULL,
    -- Audit
    SourceFile                              NVARCHAR(100) NOT NULL,
    LoadDateTime                            DATETIME2(0)  NOT NULL
        CONSTRAINT DF_stg_Incident_LoadDateTime DEFAULT (SYSDATETIME())
);

-- 24 cột nguồn + 2 cột audit
CREATE TABLE dbo.stg_Mobilisation (
    IncidentNumber            NVARCHAR(255) NULL,
    CalYear                   NVARCHAR(255) NULL,
    BoroughName               NVARCHAR(255) NULL,
    WardName                  NVARCHAR(255) NULL,
    HourOfCall                NVARCHAR(255) NULL,
    ResourceMobilisationId    NVARCHAR(255) NULL,
    Resource_Code             NVARCHAR(255) NULL,
    PerformanceReporting      NVARCHAR(255) NULL,
    DateAndTimeMobilised      NVARCHAR(255) NULL,
    DateAndTimeMobile         NVARCHAR(255) NULL,
    DateAndTimeArrived        NVARCHAR(255) NULL,
    TurnoutTimeSeconds        NVARCHAR(255) NULL,
    TravelTimeSeconds         NVARCHAR(255) NULL,
    AttendanceTimeSeconds     NVARCHAR(255) NULL,
    DateAndTimeLeft           NVARCHAR(255) NULL,
    DateAndTimeReturned       NVARCHAR(255) NULL,
    DeployedFromStation_Code  NVARCHAR(255) NULL,
    DeployedFromStation_Name  NVARCHAR(255) NULL,
    DeployedFromLocation      NVARCHAR(255) NULL,
    PumpOrder                 NVARCHAR(255) NULL,
    PlusCode_Code             NVARCHAR(255) NULL,
    PlusCode_Description      NVARCHAR(255) NULL,
    DelayCodeId               NVARCHAR(255) NULL,
    DelayCode_Description     NVARCHAR(255) NULL,
    -- Audit
    SourceFile                NVARCHAR(100) NOT NULL,
    LoadDateTime              DATETIME2(0)  NOT NULL
        CONSTRAINT DF_stg_Mobilisation_LoadDateTime DEFAULT (SYSDATETIME())
);
GO

-- Kiểm tra: số cột mỗi bảng
SELECT t.name AS TableName, COUNT(c.column_id) AS ColumnCount
FROM sys.tables t JOIN sys.columns c ON c.object_id = t.object_id
GROUP BY t.name;