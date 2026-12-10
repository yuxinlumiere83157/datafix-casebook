-- =============================================================================
-- Rimu Energy (ZRMU, Fictional NZ Electricity Retailer)
-- Core Billing & ICP Operations Schema (100% Synthetic Portfolio Dataset)
-- =============================================================================
USE RimuEnergyBilling;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. Customers
CREATE TABLE dbo.Customers (
    CustomerId           INT           NOT NULL CONSTRAINT PK_Customers PRIMARY KEY,
    CustomerCode         VARCHAR(20)   NOT NULL CONSTRAINT UQ_Customers_Code UNIQUE,
    FullName             NVARCHAR(100) NOT NULL,
    Email                NVARCHAR(120) NOT NULL,
    Segment              VARCHAR(20)   NOT NULL CONSTRAINT CK_Customers_Segment
                         CHECK (Segment IN ('RESIDENTIAL', 'SMALL_BUSINESS')),
    IsMedicallyDependent BIT           NOT NULL CONSTRAINT DF_Customers_MDC DEFAULT (0),
    CreatedAt            DATETIME2(0)  NOT NULL
);

-- 2. Tariffs / Retail Plans
CREATE TABLE dbo.Tariffs (
    TariffCode            VARCHAR(30)   NOT NULL CONSTRAINT PK_Tariffs PRIMARY KEY,
    TariffName            NVARCHAR(100) NOT NULL,
    DailyFixedChargeNzd   DECIMAL(10,4) NOT NULL,
    VariableRateNzd       DECIMAL(10,4) NOT NULL,
    TariffStatus          VARCHAR(20)   NOT NULL CONSTRAINT CK_Tariffs_Status
                          CHECK (TariffStatus IN ('ACTIVE', 'RETIRED')),
    EffectiveFrom         DATE          NOT NULL,
    EffectiveTo           DATE          NULL,
    ReplacementTariffCode VARCHAR(30)   NULL
);

-- 3. Customer Accounts
CREATE TABLE dbo.Accounts (
    AccountId        INT           NOT NULL CONSTRAINT PK_Accounts PRIMARY KEY,
    AccountNumber    VARCHAR(20)   NOT NULL CONSTRAINT UQ_Accounts_Number UNIQUE,
    CustomerId       INT           NOT NULL CONSTRAINT FK_Accounts_Customers
                     FOREIGN KEY REFERENCES dbo.Customers(CustomerId),
    TariffCode       VARCHAR(30)   NOT NULL CONSTRAINT FK_Accounts_Tariffs
                     FOREIGN KEY REFERENCES dbo.Tariffs(TariffCode),
    AccountStatus    VARCHAR(20)   NOT NULL CONSTRAINT CK_Accounts_Status
                     CHECK (AccountStatus IN ('ACTIVE', 'CLOSED')),
    BillingStatus    VARCHAR(20)   NOT NULL CONSTRAINT CK_Accounts_BillingStatus
                     CHECK (BillingStatus IN ('READY', 'BILLING_FAILED', 'ON_HOLD')),
    LastBillingError NVARCHAR(200) NULL,
    BalanceNzd       DECIMAL(12,2) NOT NULL,
    DunningStatus    VARCHAR(25)   NOT NULL CONSTRAINT CK_Accounts_DunningStatus
                     CHECK (DunningStatus IN ('NONE', 'REMINDER_QUEUED', 'SUSPENDED')),
    UpdatedAt        DATETIME2(0)  NOT NULL,
    UpdatedBy        VARCHAR(50)   NOT NULL
);

-- 4. Installation Control Points (ICPs)
CREATE TABLE dbo.Icps (
    IcpId             INT          NOT NULL CONSTRAINT PK_Icps PRIMARY KEY,
    IcpCode           VARCHAR(15)  NOT NULL CONSTRAINT UQ_Icps_Code UNIQUE,
    Region            NVARCHAR(40) NOT NULL,
    DistributorCode   VARCHAR(10)  NOT NULL,
    MepCode           VARCHAR(10)  NOT NULL,
    MeterType         VARCHAR(20)  NOT NULL CONSTRAINT CK_Icps_MeterType
                      CHECK (MeterType IN ('AMI_HHR', 'AMI_NHH')),
    CurrentTraderCode VARCHAR(10)  NOT NULL,
    RegistryStatus    VARCHAR(20)  NOT NULL CONSTRAINT CK_Icps_RegistryStatus
                      CHECK (RegistryStatus IN ('ACTIVE', 'SWITCHED_OUT'))
);

-- 5. Account-to-ICP Links
-- Note: Deliberately omits a filtered unique index on (IcpId) WHERE LinkStatus = 'ACTIVE'
-- to reproduce the legacy schema gap seen in Case 01.
CREATE TABLE dbo.AccountIcpLinks (
    AccountIcpLinkId INT          NOT NULL CONSTRAINT PK_AccountIcpLinks PRIMARY KEY,
    AccountId        INT          NOT NULL CONSTRAINT FK_AccountIcpLinks_Accounts
                     FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
    IcpId            INT          NOT NULL CONSTRAINT FK_AccountIcpLinks_Icps
                     FOREIGN KEY REFERENCES dbo.Icps(IcpId),
    EffectiveFrom    DATE         NOT NULL,
    EffectiveTo      DATE         NULL,
    LinkStatus       VARCHAR(20)  NOT NULL CONSTRAINT CK_AccountIcpLinks_Status
                     CHECK (LinkStatus IN ('ACTIVE', 'ENDED')),
    UpdatedAt        DATETIME2(0) NOT NULL,
    UpdatedBy        VARCHAR(50)  NOT NULL
);

-- 6. Meter Reads (EIEP3 / MEP Ingestion)
CREATE TABLE dbo.MeterReads (
    MeterReadId    INT           NOT NULL CONSTRAINT PK_MeterReads PRIMARY KEY,
    IcpId          INT           NOT NULL CONSTRAINT FK_MeterReads_Icps
                   FOREIGN KEY REFERENCES dbo.Icps(IcpId),
    ReadDate       DATE          NOT NULL,
    RegisterCode   VARCHAR(20)   NOT NULL,
    KwhValue       DECIMAL(12,3) NOT NULL,
    ReadType       VARCHAR(15)   NOT NULL CONSTRAINT CK_MeterReads_Type
                   CHECK (ReadType IN ('ACTUAL', 'ESTIMATE')),
    SourceFileName VARCHAR(100)  NOT NULL,
    ReadStatus     VARCHAR(20)   NOT NULL CONSTRAINT CK_MeterReads_Status
                   CHECK (ReadStatus IN ('ACTIVE', 'VOIDED')),
    VoidReason     NVARCHAR(200) NULL,
    LoadedAt       DATETIME2(0)  NOT NULL,
    UpdatedAt      DATETIME2(0)  NOT NULL,
    UpdatedBy      VARCHAR(50)   NOT NULL
);

-- 7. Invoices
CREATE TABLE dbo.Invoices (
    InvoiceId      INT           NOT NULL CONSTRAINT PK_Invoices PRIMARY KEY,
    InvoiceNumber  VARCHAR(25)   NOT NULL CONSTRAINT UQ_Invoices_Number UNIQUE,
    AccountId      INT           NOT NULL CONSTRAINT FK_Invoices_Accounts
                   FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
    PeriodStart    DATE          NOT NULL,
    PeriodEnd      DATE          NOT NULL,
    InvoiceStatus  VARCHAR(20)   NOT NULL CONSTRAINT CK_Invoices_Status
                   CHECK (InvoiceStatus IN ('DRAFT', 'ISSUED', 'PAID')),
    TotalAmountNzd DECIMAL(12,2) NOT NULL,
    UpdatedAt      DATETIME2(0)  NOT NULL,
    UpdatedBy      VARCHAR(50)   NOT NULL
);

-- 8. Invoice Lines
CREATE TABLE dbo.InvoiceLines (
    InvoiceLineId INT           NOT NULL CONSTRAINT PK_InvoiceLines PRIMARY KEY,
    InvoiceId     INT           NOT NULL CONSTRAINT FK_InvoiceLines_Invoices
                  FOREIGN KEY REFERENCES dbo.Invoices(InvoiceId),
    IcpId         INT           NOT NULL CONSTRAINT FK_InvoiceLines_Icps
                  FOREIGN KEY REFERENCES dbo.Icps(IcpId),
    MeterReadId   INT           NULL CONSTRAINT FK_InvoiceLines_MeterReads
                  FOREIGN KEY REFERENCES dbo.MeterReads(MeterReadId),
    ChargeType    VARCHAR(20)   NOT NULL CONSTRAINT CK_InvoiceLines_ChargeType
                  CHECK (ChargeType IN ('DAILY_FIXED', 'USAGE_KWH')),
    Description   NVARCHAR(150) NOT NULL,
    Quantity      DECIMAL(12,3) NOT NULL,
    UnitRateNzd   DECIMAL(10,4) NOT NULL,
    LineAmountNzd DECIMAL(12,2) NOT NULL,
    LineStatus    VARCHAR(20)   NOT NULL CONSTRAINT CK_InvoiceLines_Status
                  CHECK (LineStatus IN ('ACTIVE', 'VOIDED')),
    VoidReason    NVARCHAR(200) NULL,
    UpdatedAt     DATETIME2(0)  NOT NULL,
    UpdatedBy     VARCHAR(50)   NOT NULL
);

-- 9. Payments
CREATE TABLE dbo.Payments (
    PaymentId          INT           NOT NULL CONSTRAINT PK_Payments PRIMARY KEY,
    PaymentReference   VARCHAR(40)   NOT NULL CONSTRAINT UQ_Payments_Ref UNIQUE,
    AccountId          INT           NOT NULL CONSTRAINT FK_Payments_Accounts
                       FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
    AmountNzd          DECIMAL(12,2) NOT NULL,
    PaymentDate        DATE          NOT NULL,
    BankRemittanceText NVARCHAR(120) NOT NULL,
    AllocationStatus   VARCHAR(20)   NOT NULL CONSTRAINT CK_Payments_Status
                       CHECK (AllocationStatus IN ('ALLOCATED', 'UNALLOCATED')),
    Notes              NVARCHAR(250) NULL,
    UpdatedAt          DATETIME2(0)  NOT NULL,
    UpdatedBy          VARCHAR(50)   NOT NULL
);

-- 10. Operational Audit Log for Approved Production Data Fixes
CREATE TABLE dbo.DataFixAuditLog (
    AuditId         INT           IDENTITY(1,1) NOT NULL CONSTRAINT PK_DataFixAuditLog PRIMARY KEY,
    CaseId          VARCHAR(20)   NOT NULL,
    ChangeRequestId VARCHAR(30)   NOT NULL,
    ActionType      VARCHAR(20)   NOT NULL CONSTRAINT CK_DataFixAuditLog_Action
                    CHECK (ActionType IN ('APPLIED', 'ROLLED_BACK')),
    AffectedRows    INT           NOT NULL,
    Summary         NVARCHAR(300) NOT NULL,
    ExecutedBy      SYSNAME       NOT NULL CONSTRAINT DF_DataFixAuditLog_User DEFAULT (SUSER_SNAME()),
    ExecutedAt      DATETIME2(0)  NOT NULL CONSTRAINT DF_DataFixAuditLog_Time DEFAULT (SYSUTCDATETIME())
);
GO
