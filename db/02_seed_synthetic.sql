-- =============================================================================
-- Rimu Energy (ZRMU, Fictional NZ Electricity Retailer)
-- 100% SYNTHETIC SEED DATA — NO REAL CUSTOMERS, ACCOUNTS, ICPS, OR PAYMENTS
--
-- Non-colliding synthetic participant codes (consistent with SwitchDesk NZ):
--   Retailer:     ZRMU (Rimu Energy, Fictional)
--   Other Trader: ZTR1, ZTR2
--   Distributors: ZDN1 (Auckland), ZDN2 (Wellington), ZDN3 (Canterbury)
--   MEPs:         ZMP1, ZMP2
--   ICPs:         999...Z1/Z2/Z3... (non-colliding synthetic format)
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRANSACTION;

-- -----------------------------------------------------------------------------
-- 1. Customers (100% synthetic names & emails)
-- -----------------------------------------------------------------------------
INSERT INTO dbo.Customers (CustomerId, CustomerCode, FullName, Email, Segment, IsMedicallyDependent, CreatedAt)
VALUES
    -- Case 01: Switch-out / switch-in accounts on same ICP + healthy control
    (1001, 'CUST-1001', N'Wiremu Tane',       N'wiremu.tane@example.nz',      'RESIDENTIAL',    0, '2024-05-10T09:00:00'),
    (1002, 'CUST-1002', N'Hannah McLeod',     N'hannah.mcleod@example.nz',    'RESIDENTIAL',    0, '2026-02-26T14:20:00'),
    (1003, 'CUST-1003', N'Priya Nair',        N'priya.nair@example.nz',       'RESIDENTIAL',    0, '2025-01-15T11:00:00'),
    -- Case 02: Duplicate meter read reload / duplicate invoice lines + healthy control
    (1004, 'CUST-1004', N'Kauri Bakery Ltd',  N'accounts@kauribakery.example.nz', 'SMALL_BUSINESS', 0, '2025-03-01T08:30:00'),
    (1005, 'CUST-1005', N'Liam O''Connor',    N'liam.oconnor@example.nz',     'RESIDENTIAL',    0, '2025-04-12T10:15:00'),
    -- Case 03: Batch of 5 active accounts still pointing to retired tariff + 1 closed historical account
    (1006, 'CUST-1006', N'Mei Lin Chen',      N'meilin.chen@example.nz',      'RESIDENTIAL',    0, '2024-08-01T09:00:00'),
    (1007, 'CUST-1007', N'Sione Fale',        N'sione.fale@example.nz',       'RESIDENTIAL',    1, '2024-09-14T13:10:00'),
    (1008, 'CUST-1008', N'Claire Robertson',  N'claire.robertson@example.nz', 'RESIDENTIAL',    0, '2024-10-20T16:40:00'),
    (1009, 'CUST-1009', N'Rohan Verma',       N'rohan.verma@example.nz',      'RESIDENTIAL',    0, '2024-11-05T11:25:00'),
    (1010, 'CUST-1010', N'Becs Gallagher',    N'becs.gallagher@example.nz',   'RESIDENTIAL',    0, '2024-12-03T15:05:00'),
    (1011, 'CUST-1011', N'Archive Tenant',    N'archive.tenant@example.nz',   'RESIDENTIAL',    0, '2023-06-01T09:00:00'),
    -- Case 04: Misallocated payment between ACC-10042 (payer) and ACC-10024 (wrong recipient)
    (1012, 'CUST-1012', N'Aroha Patel',       N'aroha.patel@example.nz',      'RESIDENTIAL',    0, '2025-02-18T10:00:00'),
    (1013, 'CUST-1013', N'Tama Kauri',        N'tama.kauri@example.nz',       'RESIDENTIAL',    0, '2025-06-22T12:30:00');

-- -----------------------------------------------------------------------------
-- 2. Tariffs (Retired vs Active plans after 2026-03-01 price change)
-- -----------------------------------------------------------------------------
INSERT INTO dbo.Tariffs (TariffCode, TariffName, DailyFixedChargeNzd, VariableRateNzd, TariffStatus, EffectiveFrom, EffectiveTo, ReplacementTariffCode)
VALUES
    ('RES-STD-2025', N'Residential Standard 2025 (Retired)', 1.2000, 0.2850, 'RETIRED', '2025-03-01', '2026-02-28', 'RES-STD-2026'),
    ('RES-STD-2026', N'Residential Standard 2026',           1.3500, 0.3050, 'ACTIVE',  '2026-03-01', NULL,         NULL),
    ('SMB-STD-2026', N'Small Business Standard 2026',        1.8000, 0.3200, 'ACTIVE',  '2026-03-01', NULL,         NULL);

-- -----------------------------------------------------------------------------
-- 3. Accounts
-- -----------------------------------------------------------------------------
INSERT INTO dbo.Accounts (AccountId, AccountNumber, CustomerId, TariffCode, AccountStatus, BillingStatus, LastBillingError, BalanceNzd, DunningStatus, UpdatedAt, UpdatedBy)
VALUES
    -- Case 01 accounts
    (10011, 'ACC-10011', 1001, 'RES-STD-2025', 'CLOSED', 'ON_HOLD',        NULL, 0.00,    'NONE',            '2026-02-28T17:00:00', 'switch-job'),
    (10012, 'ACC-10012', 1002, 'RES-STD-2026', 'ACTIVE', 'READY',          NULL, 0.00,    'NONE',            '2026-03-01T08:00:00', 'switch-job'),
    (10013, 'ACC-10013', 1003, 'RES-STD-2026', 'ACTIVE', 'READY',          NULL, 114.20,  'NONE',            '2026-03-01T08:00:00', 'billing-job'),
    -- Case 02 accounts
    (10021, 'ACC-10021', 1004, 'SMB-STD-2026', 'ACTIVE', 'READY',          NULL, 0.00,    'NONE',            '2026-03-02T06:00:00', 'billing-job'),
    (10022, 'ACC-10022', 1005, 'RES-STD-2026', 'ACTIVE', 'READY',          NULL, 0.00,    'NONE',            '2026-03-02T06:00:00', 'billing-job'),
    -- Case 03 accounts: 5 active accounts left on retired tariff RES-STD-2025
    (10031, 'ACC-10031', 1006, 'RES-STD-2025', 'ACTIVE', 'BILLING_FAILED', N'ERR_RETIRED_TARIFF: Tariff RES-STD-2025 retired on 2026-02-28', 0.00, 'NONE', '2026-03-05T02:14:00', 'billing-batch'),
    (10032, 'ACC-10032', 1007, 'RES-STD-2025', 'ACTIVE', 'BILLING_FAILED', N'ERR_RETIRED_TARIFF: Tariff RES-STD-2025 retired on 2026-02-28', 0.00, 'NONE', '2026-03-05T02:14:00', 'billing-batch'),
    (10033, 'ACC-10033', 1008, 'RES-STD-2025', 'ACTIVE', 'BILLING_FAILED', N'ERR_RETIRED_TARIFF: Tariff RES-STD-2025 retired on 2026-02-28', 0.00, 'NONE', '2026-03-05T02:14:00', 'billing-batch'),
    (10034, 'ACC-10034', 1009, 'RES-STD-2025', 'ACTIVE', 'BILLING_FAILED', N'ERR_RETIRED_TARIFF: Tariff RES-STD-2025 retired on 2026-02-28', 0.00, 'NONE', '2026-03-05T02:14:00', 'billing-batch'),
    (10035, 'ACC-10035', 1010, 'RES-STD-2025', 'ACTIVE', 'BILLING_FAILED', N'ERR_RETIRED_TARIFF: Tariff RES-STD-2025 retired on 2026-02-28', 0.00, 'NONE', '2026-03-05T02:14:00', 'billing-batch'),
    -- Case 03 negative control: CLOSED historical account still referencing retired tariff (must NOT be modified)
    (10036, 'ACC-10036', 1011, 'RES-STD-2025', 'CLOSED', 'ON_HOLD',        NULL, 0.00,    'NONE',            '2025-11-30T18:00:00', 'account-close'),
    -- Case 04 accounts: ACC-10024 got -$285.50 credit by mistake; ACC-10042 still owes $285.50 with dunning queued
    (10024, 'ACC-10024', 1012, 'RES-STD-2026', 'ACTIVE', 'READY',          NULL, -285.50, 'NONE',            '2026-03-14T21:05:00', 'bank-remit-job'),
    (10042, 'ACC-10042', 1013, 'RES-STD-2026', 'ACTIVE', 'READY',          NULL,  285.50, 'REMINDER_QUEUED', '2026-03-15T07:00:00', 'dunning-job');

-- -----------------------------------------------------------------------------
-- 4. Installation Control Points (Synthetic 999...Z* ICP codes)
-- -----------------------------------------------------------------------------
INSERT INTO dbo.Icps (IcpId, IcpCode, Region, DistributorCode, MepCode, MeterType, CurrentTraderCode, RegistryStatus)
VALUES
    (501, '9990979009Z2925', N'Wellington', 'ZDN2', 'ZMP1', 'AMI_HHR', 'ZRMU', 'ACTIVE'), -- Case 01 (matches SD-1111)
    (502, '9990242542Z1A01', N'Auckland',   'ZDN1', 'ZMP1', 'AMI_HHR', 'ZRMU', 'ACTIVE'), -- Healthy control ICP
    (503, '9990567221Z1D76', N'Auckland',   'ZDN1', 'ZMP1', 'AMI_NHH', 'ZRMU', 'ACTIVE'), -- Case 02 (matches SD-1059)
    (504, '9990575140Z30F4', N'Canterbury', 'ZDN3', 'ZMP2', 'AMI_HHR', 'ZRMU', 'ACTIVE'), -- Healthy billing control
    (505, '9990844386Z152A', N'Auckland',   'ZDN1', 'ZMP2', 'AMI_HHR', 'ZRMU', 'ACTIVE'), -- Case 03 primary ICP (matches SD-1094)
    (506, '9990852305Z37B5', N'Canterbury', 'ZDN3', 'ZMP2', 'AMI_HHR', 'ZRMU', 'ACTIVE'), -- Case 03 batch
    (507, '9990860224Z1891', N'Auckland',   'ZDN1', 'ZMP1', 'AMI_HHR', 'ZRMU', 'ACTIVE'), -- Case 03 batch
    (508, '9990868143Z10C9', N'Auckland',   'ZDN1', 'ZMP1', 'AMI_HHR', 'ZRMU', 'ACTIVE'), -- Case 03 batch
    (509, '9990876062Z3F28', N'Canterbury', 'ZDN3', 'ZMP2', 'AMI_NHH', 'ZRMU', 'ACTIVE'), -- Case 03 batch
    (510, '9990907738Z3BE9', N'Canterbury', 'ZDN3', 'ZMP1', 'AMI_HHR', 'ZRMU', 'ACTIVE'), -- Case 04 wrong-recipient ICP
    (511, '9990915657Z13E1', N'Auckland',   'ZDN1', 'ZMP1', 'AMI_HHR', 'ZRMU', 'ACTIVE'); -- Case 04 intended-payer ICP (matches SD-1103)

-- -----------------------------------------------------------------------------
-- 5. Account-ICP Links
-- Case 01 Fault: IcpId 501 has TWO ACTIVE links (2001 from closed ACC-10011 and 2002 from active ACC-10012)
-- -----------------------------------------------------------------------------
INSERT INTO dbo.AccountIcpLinks (AccountIcpLinkId, AccountId, IcpId, EffectiveFrom, EffectiveTo, LinkStatus, UpdatedAt, UpdatedBy)
VALUES
    -- Case 01 fault pair on ICP 9990979009Z2925
    (2001, 10011, 501, '2024-05-10', NULL,         'ACTIVE', '2024-05-10T09:05:00', 'switch-job'),
    (2002, 10012, 501, '2026-03-01', NULL,         'ACTIVE', '2026-03-01T08:00:00', 'switch-job'),
    -- Healthy control: properly ended historical link + single active link on ICP 502
    (2003, 10036, 502, '2023-06-01', '2025-01-14', 'ENDED',  '2025-01-14T18:00:00', 'switch-job'),
    (2004, 10013, 502, '2025-01-15', NULL,         'ACTIVE', '2025-01-15T11:05:00', 'switch-job'),
    -- Case 02 links
    (2005, 10021, 503, '2025-03-01', NULL,         'ACTIVE', '2025-03-01T08:35:00', 'switch-job'),
    (2006, 10022, 504, '2025-04-12', NULL,         'ACTIVE', '2025-04-12T10:20:00', 'switch-job'),
    -- Case 03 links
    (2007, 10031, 505, '2024-08-01', NULL,         'ACTIVE', '2024-08-01T09:05:00', 'switch-job'),
    (2008, 10032, 506, '2024-09-14', NULL,         'ACTIVE', '2024-09-14T13:15:00', 'switch-job'),
    (2009, 10033, 507, '2024-10-20', NULL,         'ACTIVE', '2024-10-20T16:45:00', 'switch-job'),
    (2010, 10034, 508, '2024-11-05', NULL,         'ACTIVE', '2024-11-05T11:30:00', 'switch-job'),
    (2011, 10035, 509, '2024-12-03', NULL,         'ACTIVE', '2024-12-03T15:10:00', 'switch-job'),
    -- Case 04 links
    (2012, 10024, 510, '2025-02-18', NULL,         'ACTIVE', '2025-02-18T10:05:00', 'switch-job'),
    (2013, 10042, 511, '2025-06-22', NULL,         'ACTIVE', '2025-06-22T12:35:00', 'switch-job');

-- -----------------------------------------------------------------------------
-- 6. Meter Reads
-- Case 02 Fault: Reads 3003 and 3004 are exact duplicates from _RELOAD file
-- -----------------------------------------------------------------------------
INSERT INTO dbo.MeterReads (MeterReadId, IcpId, ReadDate, RegisterCode, KwhValue, ReadType, SourceFileName, ReadStatus, VoidReason, LoadedAt, UpdatedAt, UpdatedBy)
VALUES
    -- Case 02 original reads for ICP 503 (9990567221Z1D76)
    (3001, 503, '2026-02-15', 'UN24', 320.000, 'ACTUAL', 'EIEP3_ZMP1_20260301_01.csv',        'ACTIVE', NULL, '2026-03-01T01:10:00', '2026-03-01T01:10:00', 'mep-loader'),
    (3002, 503, '2026-02-28', 'UN24', 310.000, 'ACTUAL', 'EIEP3_ZMP1_20260301_01.csv',        'ACTIVE', NULL, '2026-03-01T01:10:00', '2026-03-01T01:10:00', 'mep-loader'),
    -- Case 02 duplicate reads injected by manual file reload without idempotency key
    (3003, 503, '2026-02-15', 'UN24', 320.000, 'ACTUAL', 'EIEP3_ZMP1_20260301_01_RELOAD.csv', 'ACTIVE', NULL, '2026-03-01T03:45:00', '2026-03-01T03:45:00', 'mep-loader'),
    (3004, 503, '2026-02-28', 'UN24', 310.000, 'ACTUAL', 'EIEP3_ZMP1_20260301_01_RELOAD.csv', 'ACTIVE', NULL, '2026-03-01T03:45:00', '2026-03-01T03:45:00', 'mep-loader'),
    -- Healthy control reads for ICP 504
    (3005, 504, '2026-02-15', 'UN24', 200.000, 'ACTUAL', 'EIEP3_ZMP2_20260301_01.csv',        'ACTIVE', NULL, '2026-03-01T01:20:00', '2026-03-01T01:20:00', 'mep-loader'),
    (3006, 504, '2026-02-28', 'UN24', 210.000, 'ACTUAL', 'EIEP3_ZMP2_20260301_01.csv',        'ACTIVE', NULL, '2026-03-01T01:20:00', '2026-03-01T01:20:00', 'mep-loader');

-- -----------------------------------------------------------------------------
-- 7. Invoices & 8. Invoice Lines
-- Case 02 Fault: Draft Invoice 7001 includes duplicate lines 8004 & 8005 ($453.60 vs true $252.00)
-- -----------------------------------------------------------------------------
INSERT INTO dbo.Invoices (InvoiceId, InvoiceNumber, AccountId, PeriodStart, PeriodEnd, InvoiceStatus, TotalAmountNzd, UpdatedAt, UpdatedBy)
VALUES
    (7001, 'INV-2026-0301', 10021, '2026-02-01', '2026-02-28', 'DRAFT',  453.60, '2026-03-02T06:00:00', 'billing-job'),
    (7002, 'INV-2026-0302', 10022, '2026-02-01', '2026-02-28', 'ISSUED', 162.85, '2026-03-02T06:05:00', 'billing-job'),
    (7003, 'INV-2026-0303', 10042, '2026-02-01', '2026-02-28', 'ISSUED', 285.50, '2026-03-02T06:10:00', 'billing-job');

INSERT INTO dbo.InvoiceLines (InvoiceLineId, InvoiceId, IcpId, MeterReadId, ChargeType, Description, Quantity, UnitRateNzd, LineAmountNzd, LineStatus, VoidReason, UpdatedAt, UpdatedBy)
VALUES
    -- Case 02 Invoice 7001 (valid lines = 50.40 + 102.40 + 99.20 = 252.00; duplicates add 201.60 -> 453.60)
    (8001, 7001, 503, NULL, 'DAILY_FIXED', N'Daily Fixed Charge (28 days)',             28.000,  1.8000,  50.40, 'ACTIVE', NULL, '2026-03-02T06:00:00', 'billing-job'),
    (8002, 7001, 503, 3001, 'USAGE_KWH',   N'Electricity Usage UN24 (2026-02-15)',     320.000,  0.3200, 102.40, 'ACTIVE', NULL, '2026-03-02T06:00:00', 'billing-job'),
    (8003, 7001, 503, 3002, 'USAGE_KWH',   N'Electricity Usage UN24 (2026-02-28)',     310.000,  0.3200,  99.20, 'ACTIVE', NULL, '2026-03-02T06:00:00', 'billing-job'),
    (8004, 7001, 503, 3003, 'USAGE_KWH',   N'Electricity Usage UN24 (2026-02-15)',     320.000,  0.3200, 102.40, 'ACTIVE', NULL, '2026-03-02T06:00:00', 'billing-job'),
    (8005, 7001, 503, 3004, 'USAGE_KWH',   N'Electricity Usage UN24 (2026-02-28)',     310.000,  0.3200,  99.20, 'ACTIVE', NULL, '2026-03-02T06:00:00', 'billing-job'),
    -- Healthy control Invoice 7002 (37.80 + 61.00 + 64.05 = 162.85)
    (8006, 7002, 504, NULL, 'DAILY_FIXED', N'Daily Fixed Charge (28 days)',             28.000,  1.3500,  37.80, 'ACTIVE', NULL, '2026-03-02T06:05:00', 'billing-job'),
    (8007, 7002, 504, 3005, 'USAGE_KWH',   N'Electricity Usage UN24 (2026-02-15)',     200.000,  0.3050,  61.00, 'ACTIVE', NULL, '2026-03-02T06:05:00', 'billing-job'),
    (8008, 7002, 504, 3006, 'USAGE_KWH',   N'Electricity Usage UN24 (2026-02-28)',     210.000,  0.3050,  64.05, 'ACTIVE', NULL, '2026-03-02T06:05:00', 'billing-job'),
    -- Case 04 Invoice 7003 for ACC-10042 ($285.50)
    (8009, 7003, 511, NULL, 'DAILY_FIXED', N'Monthly Energy & Fixed Charges (Feb 2026)', 1.000, 285.5000, 285.50, 'ACTIVE', NULL, '2026-03-02T06:10:00', 'billing-job');

-- -----------------------------------------------------------------------------
-- 9. Payments
-- Case 04 Fault: Payment 90014 ($285.50) from Tama Kauri (ACC-10042) posted to ACC-10024 due to typo
-- -----------------------------------------------------------------------------
INSERT INTO dbo.Payments (PaymentId, PaymentReference, AccountId, AmountNzd, PaymentDate, BankRemittanceText, AllocationStatus, Notes, UpdatedAt, UpdatedBy)
VALUES
    (90013, 'PAY-2026-90013', 10022, 162.85, '2026-03-10', N'BILL PAY 10022 - L. OCONNOR', 'ALLOCATED', NULL, '2026-03-10T21:00:00', 'bank-remit-job'),
    (90014, 'PAY-2026-90014', 10024, 285.50, '2026-03-14', N'BILL PAY 10024 - T. KAURI',   'ALLOCATED', NULL, '2026-03-14T21:05:00', 'bank-remit-job');

COMMIT TRANSACTION;
GO
