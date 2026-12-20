/* 02_tables.sql
   CSE3055 - Concert & Theater Ticket Reservation and Management System
   Create parent tables before dependent tables.
   The database is selected in 01_create_database.sql.
*/

-- Required SET options for the filtered indexes.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

CREATE TABLE dbo.APP_USER (
    UserID INT IDENTITY(1,1) NOT NULL,
    FirstName NVARCHAR(50) NOT NULL,
    LastName NVARCHAR(50) NOT NULL,
    Email NVARCHAR(254) NOT NULL,
    PasswordHash NVARCHAR(255) NOT NULL,
    RegistrationDate DATETIME2(0) NOT NULL
        CONSTRAINT DF_APP_USER_RegistrationDate DEFAULT (SYSUTCDATETIME()),
    AccountStatus NVARCHAR(12) NOT NULL,
    UserRole NVARCHAR(20) NOT NULL,

    CONSTRAINT PK_APP_USER PRIMARY KEY (UserID),
    CONSTRAINT UQ_APP_USER_Email UNIQUE (Email),
    CONSTRAINT CK_APP_USER_AccountStatus
        CHECK (AccountStatus IN ('Active', 'Inactive', 'Suspended')),
    CONSTRAINT CK_APP_USER_UserRole
        CHECK (UserRole IN ('Customer', 'Organizer', 'Admin', 'VenueManager'))
);
GO

CREATE TABLE dbo.CUSTOMER (
    UserID INT NOT NULL,
    DateOfBirth DATE NOT NULL,
    BillingStreet NVARCHAR(200) NOT NULL,
    BillingDistrict NVARCHAR(100) NOT NULL,
    BillingCity NVARCHAR(100) NOT NULL,
    BillingPostalCode NVARCHAR(10) NOT NULL,
    PreferredEventType NVARCHAR(10) NOT NULL,
    ReferrerCustomerID INT NULL,

    CONSTRAINT PK_CUSTOMER PRIMARY KEY (UserID),
    CONSTRAINT FK_CUSTOMER_APP_USER_UserID
        FOREIGN KEY (UserID) REFERENCES dbo.APP_USER(UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_CUSTOMER_CUSTOMER_ReferrerCustomerID
        FOREIGN KEY (ReferrerCustomerID) REFERENCES dbo.CUSTOMER(UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_CUSTOMER_PreferredEventType
        CHECK (PreferredEventType IN ('Concert', 'Theater', 'Both')),
    CONSTRAINT CK_CUSTOMER_NoSelfReferral
        CHECK (ReferrerCustomerID IS NULL OR ReferrerCustomerID <> UserID)
);
GO

CREATE TABLE dbo.ADMIN (
    UserID INT NOT NULL,
    EmployeeNumber NVARCHAR(30) NOT NULL,
    AccessLevel NVARCHAR(12) NOT NULL,
    HireDate DATE NOT NULL,

    CONSTRAINT PK_ADMIN PRIMARY KEY (UserID),
    CONSTRAINT FK_ADMIN_APP_USER_UserID
        FOREIGN KEY (UserID) REFERENCES dbo.APP_USER(UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT UQ_ADMIN_EmployeeNumber UNIQUE (EmployeeNumber),
    CONSTRAINT CK_ADMIN_AccessLevel CHECK (AccessLevel IN ('Standard', 'SuperAdmin'))
);
GO

CREATE TABLE dbo.ORGANIZER (
    UserID INT NOT NULL,
    OrganizationName NVARCHAR(150) NOT NULL,
    TaxNumber CHAR(10) NOT NULL,
    BusinessStreet NVARCHAR(200) NOT NULL,
    BusinessDistrict NVARCHAR(100) NOT NULL,
    BusinessCity NVARCHAR(100) NOT NULL,
    BusinessPostalCode NVARCHAR(10) NOT NULL,
    VerificationStatus NVARCHAR(12) NOT NULL,
    VerifiedByAdminID INT NULL,

    CONSTRAINT PK_ORGANIZER PRIMARY KEY (UserID),
    CONSTRAINT FK_ORGANIZER_APP_USER_UserID
        FOREIGN KEY (UserID) REFERENCES dbo.APP_USER(UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_ORGANIZER_ADMIN_VerifiedByAdminID
        FOREIGN KEY (VerifiedByAdminID) REFERENCES dbo.ADMIN(UserID)
        ON DELETE SET NULL ON UPDATE NO ACTION,
    CONSTRAINT UQ_ORGANIZER_TaxNumber UNIQUE (TaxNumber),
    CONSTRAINT CK_ORGANIZER_TaxNumber
        CHECK (LEN(TaxNumber) = 10 AND TaxNumber NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_ORGANIZER_VerificationStatus
        CHECK (VerificationStatus IN ('Pending', 'Verified', 'Rejected'))
);
GO

CREATE TABLE dbo.VENUE_MANAGER (
    UserID INT NOT NULL,
    EmployeeNumber NVARCHAR(30) NOT NULL,
    HireDate DATE NOT NULL,
    EmploymentStatus NVARCHAR(10) NOT NULL,

    CONSTRAINT PK_VENUE_MANAGER PRIMARY KEY (UserID),
    CONSTRAINT FK_VENUE_MANAGER_APP_USER_UserID
        FOREIGN KEY (UserID) REFERENCES dbo.APP_USER(UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT UQ_VENUE_MANAGER_EmployeeNumber UNIQUE (EmployeeNumber),
    CONSTRAINT CK_VENUE_MANAGER_EmploymentStatus
        CHECK (EmploymentStatus IN ('FullTime', 'PartTime'))
);
GO

CREATE TABLE dbo.USER_PHONE (
    UserID INT NOT NULL,
    PhoneNumber NVARCHAR(20) NOT NULL,

    CONSTRAINT PK_USER_PHONE PRIMARY KEY (UserID, PhoneNumber),
    CONSTRAINT FK_USER_PHONE_APP_USER_UserID
        FOREIGN KEY (UserID) REFERENCES dbo.APP_USER(UserID)
        ON DELETE CASCADE ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.[VENUE] (
    VenueID INT IDENTITY(1,1) NOT NULL,
    VenueManagerID INT NOT NULL,
    VenueName NVARCHAR(150) NOT NULL,
    Street NVARCHAR(200) NOT NULL,
    District NVARCHAR(100) NOT NULL,
    City NVARCHAR(100) NOT NULL,
    PostalCode NVARCHAR(10) NOT NULL,
    ContactPhone NVARCHAR(20) NOT NULL,
    VenueStatus NVARCHAR(20) NOT NULL,
    CONSTRAINT PK_VENUE PRIMARY KEY (VenueID),
    CONSTRAINT FK_VENUE_VENUE_MANAGER_VenueManagerID
        FOREIGN KEY (VenueManagerID) REFERENCES dbo.[VENUE_MANAGER] (UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_VENUE_VenueStatus CHECK (VenueStatus IN (N'Active', N'Inactive', N'UnderMaintenance'))
);
GO

CREATE TABLE dbo.[HALL] (
    HallID INT IDENTITY(1,1) NOT NULL,
    VenueID INT NOT NULL,
    HallName NVARCHAR(100) NOT NULL,
    HallType NVARCHAR(15) NOT NULL,
    FloorNumber INT NOT NULL,
    HallStatus NVARCHAR(20) NOT NULL,
    CONSTRAINT PK_HALL PRIMARY KEY (HallID),
    CONSTRAINT FK_HALL_VENUE_VenueID
        FOREIGN KEY (VenueID) REFERENCES dbo.[VENUE] (VenueID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_HALL_HallType CHECK (HallType IN (N'Concert', N'Theater', N'Multipurpose')),
    CONSTRAINT CK_HALL_HallStatus CHECK (HallStatus IN (N'Active', N'Inactive', N'UnderMaintenance'))
);
GO

CREATE TABLE dbo.[SEAT_CATEGORY] (
    CategoryID INT IDENTITY(1,1) NOT NULL,
    CategoryTier NVARCHAR(10) NOT NULL,
    CategoryName NVARCHAR(80) NOT NULL,
    CategoryDescription NVARCHAR(500) NOT NULL,
    PriceMultiplier DECIMAL(8,4) NOT NULL,
    CategoryDisplayName AS (CONVERT(NVARCHAR(100), CategoryTier + N': ' + CategoryName)) PERSISTED,
    CONSTRAINT PK_SEAT_CATEGORY PRIMARY KEY (CategoryID),
    CONSTRAINT UQ_SEAT_CATEGORY_CategoryTier_CategoryName UNIQUE (CategoryTier, CategoryName),
    CONSTRAINT CK_SEAT_CATEGORY_CategoryTier CHECK (CategoryTier IN (N'VIP', N'Premium', N'Standard', N'Economy')),
    CONSTRAINT CK_SEAT_CATEGORY_PriceMultiplier CHECK (PriceMultiplier > 0)
);
GO

CREATE TABLE dbo.[SEAT] (
    HallID INT NOT NULL,
    SeatNo INT NOT NULL,
    SeatID INT IDENTITY(1,1) NOT NULL,
    CategoryID INT NOT NULL,
    RowNo NVARCHAR(10) NOT NULL,
    SeatStatus NVARCHAR(20) NOT NULL,
    IsAccessible BIT NOT NULL CONSTRAINT DF_SEAT_IsAccessible DEFAULT (0),
    SeatLabel AS (CONVERT(NVARCHAR(32), N'H' + CONVERT(NVARCHAR(11), HallID) + N'-S' + CONVERT(NVARCHAR(11), SeatNo))) PERSISTED,
    CONSTRAINT PK_SEAT PRIMARY KEY (HallID, SeatNo),
    CONSTRAINT UQ_SEAT_SeatID UNIQUE (SeatID),
    CONSTRAINT FK_SEAT_HALL_HallID
        FOREIGN KEY (HallID) REFERENCES dbo.[HALL] (HallID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_SEAT_SEAT_CATEGORY_CategoryID
        FOREIGN KEY (CategoryID) REFERENCES dbo.[SEAT_CATEGORY] (CategoryID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_SEAT_SeatStatus CHECK (SeatStatus IN (N'Active', N'Inactive', N'UnderMaintenance')),
    CONSTRAINT CK_SEAT_SeatNo CHECK (SeatNo > 0)
);
GO

CREATE TABLE dbo.[EVENT_GENRE] (
    GenreID INT IDENTITY(1,1) NOT NULL,
    GenreName NVARCHAR(80) NOT NULL,
    EventType NVARCHAR(10) NOT NULL,
    CONSTRAINT PK_EVENT_GENRE PRIMARY KEY (GenreID),
    CONSTRAINT UQ_EVENT_GENRE_EventType_GenreName UNIQUE (EventType, GenreName),
    CONSTRAINT CK_EVENT_GENRE_EventType CHECK (EventType IN (N'Concert', N'Theater'))
);
GO

CREATE TABLE dbo.[EVENT] (
    EventID INT IDENTITY(1,1) NOT NULL,
    OrganizerID INT NOT NULL,
    GenreID INT NOT NULL,
    EventName NVARCHAR(150) NOT NULL,
    EventDescription NVARCHAR(1000) NOT NULL,
    Duration INT NOT NULL,
    BasePrice DECIMAL(12,2) NOT NULL,
    EventStatus NVARCHAR(12) NOT NULL,
    CONSTRAINT PK_EVENT PRIMARY KEY (EventID),
    CONSTRAINT FK_EVENT_ORGANIZER_OrganizerID
        FOREIGN KEY (OrganizerID) REFERENCES dbo.[ORGANIZER] (UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_EVENT_EVENT_GENRE_GenreID
        FOREIGN KEY (GenreID) REFERENCES dbo.[EVENT_GENRE] (GenreID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_EVENT_EventStatus CHECK (EventStatus IN (N'Draft', N'Published', N'Cancelled', N'Completed')),
    CONSTRAINT CK_EVENT_Duration CHECK (Duration > 0),
    CONSTRAINT CK_EVENT_BasePrice CHECK (BasePrice >= 0)
);
GO

CREATE TABLE dbo.[EVENT_SESSION] (
    SessionID INT IDENTITY(1,1) NOT NULL,
    EventID INT NOT NULL,
    HallID INT NOT NULL,
    StartDateTime DATETIME2(0) NOT NULL,
    EndDateTime DATETIME2(0) NOT NULL,
    SalesStartDateTime DATETIME2(0) NOT NULL,
    SalesEndDateTime DATETIME2(0) NOT NULL,
    SessionStatus NVARCHAR(12) NOT NULL,
    CONSTRAINT PK_EVENT_SESSION PRIMARY KEY (SessionID),
    CONSTRAINT FK_EVENT_SESSION_EVENT_EventID
        FOREIGN KEY (EventID) REFERENCES dbo.[EVENT] (EventID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_EVENT_SESSION_HALL_HallID
        FOREIGN KEY (HallID) REFERENCES dbo.[HALL] (HallID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_EVENT_SESSION_SessionStatus CHECK (SessionStatus IN (N'Scheduled', N'Cancelled', N'Completed')),
    CONSTRAINT CK_EVENT_SESSION_SessionPeriod CHECK (EndDateTime > StartDateTime),
    CONSTRAINT CK_EVENT_SESSION_SalesPeriod CHECK (SalesStartDateTime < SalesEndDateTime AND SalesEndDateTime <= StartDateTime)
);
GO

CREATE TABLE dbo.[SESSION_CATEGORY] (
    SessionID INT NOT NULL,
    CategoryID INT NOT NULL,
    CategorySalesLimit INT NOT NULL,
    CONSTRAINT PK_SESSION_CATEGORY PRIMARY KEY (SessionID, CategoryID),
    CONSTRAINT FK_SESSION_CATEGORY_EVENT_SESSION_SessionID
        FOREIGN KEY (SessionID) REFERENCES dbo.[EVENT_SESSION] (SessionID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_SESSION_CATEGORY_SEAT_CATEGORY_CategoryID
        FOREIGN KEY (CategoryID) REFERENCES dbo.[SEAT_CATEGORY] (CategoryID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_SESSION_CATEGORY_CategorySalesLimit CHECK (CategorySalesLimit >= 0)
);
GO

CREATE TABLE dbo.[SESSION_SEAT] (
    SessionSeatID INT IDENTITY(1,1) NOT NULL,
    SessionID INT NOT NULL,
    SeatID INT NOT NULL,
    AvailabilityStatus NVARCHAR(12) NOT NULL,
    LastUpdatedDateTime DATETIME2(0) NOT NULL CONSTRAINT DF_SESSION_SEAT_LastUpdatedDateTime DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_SESSION_SEAT PRIMARY KEY (SessionSeatID),
    CONSTRAINT UQ_SESSION_SEAT_SessionID_SeatID UNIQUE (SessionID, SeatID),
    CONSTRAINT FK_SESSION_SEAT_EVENT_SESSION_SessionID
        FOREIGN KEY (SessionID) REFERENCES dbo.[EVENT_SESSION] (SessionID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_SESSION_SEAT_SEAT_SeatID
        FOREIGN KEY (SeatID) REFERENCES dbo.[SEAT] (SeatID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_SESSION_SEAT_AvailabilityStatus CHECK (AvailabilityStatus IN (N'Available', N'Reserved', N'Sold', N'Blocked'))
);
GO

CREATE TABLE dbo.[RESERVATION] (
    ReservationID INT IDENTITY(1,1) NOT NULL,
    CustomerID INT NOT NULL,
    ReservationDateTime DATETIME2(0) NOT NULL,
    ExpirationDateTime DATETIME2(0) NOT NULL,
    ReservationStatus NVARCHAR(12) NOT NULL,
    TotalAmount DECIMAL(12,2) NOT NULL CONSTRAINT DF_RESERVATION_TotalAmount DEFAULT (0),
    CONSTRAINT PK_RESERVATION PRIMARY KEY (ReservationID),
    CONSTRAINT FK_RESERVATION_CUSTOMER_CustomerID
        FOREIGN KEY (CustomerID) REFERENCES dbo.[CUSTOMER] (UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_RESERVATION_ReservationStatus CHECK (ReservationStatus IN (N'Pending', N'Confirmed', N'Cancelled', N'Expired')),
    CONSTRAINT CK_RESERVATION_Expiration CHECK (ExpirationDateTime > ReservationDateTime),
    CONSTRAINT CK_RESERVATION_TotalAmount CHECK (TotalAmount >= 0)
);
GO

CREATE TABLE dbo.[TICKET_PACKAGE] (
    PackageID INT IDENTITY(1,1) NOT NULL,
    OrganizerID INT NOT NULL,
    PackageName NVARCHAR(150) NOT NULL,
    PackageDescription NVARCHAR(500) NOT NULL,
    DiscountRate DECIMAL(5,2) NOT NULL,
    SalesStartDateTime DATETIME2(0) NOT NULL,
    SalesEndDateTime DATETIME2(0) NOT NULL,
    PackageStatus NVARCHAR(10) NOT NULL,
    CONSTRAINT PK_TICKET_PACKAGE PRIMARY KEY (PackageID),
    CONSTRAINT FK_TICKET_PACKAGE_ORGANIZER_OrganizerID
        FOREIGN KEY (OrganizerID) REFERENCES dbo.[ORGANIZER] (UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_TICKET_PACKAGE_PackageStatus CHECK (PackageStatus IN (N'Active', N'Inactive', N'Expired')),
    CONSTRAINT CK_TICKET_PACKAGE_DiscountRate CHECK (DiscountRate >= 0 AND DiscountRate < 100),
    CONSTRAINT CK_TICKET_PACKAGE_SalesPeriod CHECK (SalesEndDateTime > SalesStartDateTime)
);
GO

CREATE TABLE dbo.[PACKAGE_EVENT] (
    PackageEventID INT IDENTITY(1,1) NOT NULL,
    PackageID INT NOT NULL,
    SessionID INT NOT NULL,
    AddedDateTime DATETIME2(0) NOT NULL,
    DisplayOrder INT NOT NULL,
    CONSTRAINT PK_PACKAGE_EVENT PRIMARY KEY (PackageEventID),
    CONSTRAINT UQ_PACKAGE_EVENT_PackageID_SessionID UNIQUE (PackageID, SessionID),
    CONSTRAINT FK_PACKAGE_EVENT_TICKET_PACKAGE_PackageID
        FOREIGN KEY (PackageID) REFERENCES dbo.[TICKET_PACKAGE] (PackageID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_PACKAGE_EVENT_EVENT_SESSION_SessionID
        FOREIGN KEY (SessionID) REFERENCES dbo.[EVENT_SESSION] (SessionID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_PACKAGE_EVENT_DisplayOrder CHECK (DisplayOrder > 0)
);
GO

CREATE TABLE dbo.[TICKET] (
    TicketID INT IDENTITY(1,1) NOT NULL,
    ReservationID INT NOT NULL,
    SessionSeatID INT NOT NULL,
    PackageID INT NULL,
    TicketCode NVARCHAR(50) NULL,
    IssueDateTime DATETIME2(0) NULL,
    TicketPrice DECIMAL(12,2) NOT NULL,
    TicketStatus NVARCHAR(12) NOT NULL,
    CONSTRAINT PK_TICKET PRIMARY KEY (TicketID),
    CONSTRAINT FK_TICKET_RESERVATION_ReservationID
        FOREIGN KEY (ReservationID) REFERENCES dbo.[RESERVATION] (ReservationID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_TICKET_SESSION_SEAT_SessionSeatID
        FOREIGN KEY (SessionSeatID) REFERENCES dbo.[SESSION_SEAT] (SessionSeatID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_TICKET_TICKET_PACKAGE_PackageID
        FOREIGN KEY (PackageID) REFERENCES dbo.[TICKET_PACKAGE] (PackageID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_TICKET_TicketStatus CHECK (TicketStatus IN (N'Reserved', N'Issued', N'Used', N'Cancelled', N'Refunded')),
    CONSTRAINT CK_TICKET_TicketPrice CHECK (TicketPrice >= 0),
    CONSTRAINT CK_TICKET_Issuance CHECK ((TicketStatus = N'Reserved' AND TicketCode IS NULL AND IssueDateTime IS NULL)
        OR (TicketStatus IN (N'Issued', N'Used', N'Refunded') AND TicketCode IS NOT NULL AND IssueDateTime IS NOT NULL)
        OR (TicketStatus = N'Cancelled' AND ((TicketCode IS NULL AND IssueDateTime IS NULL)
            OR (TicketCode IS NOT NULL AND IssueDateTime IS NOT NULL))))
);
GO

CREATE TABLE dbo.[PAYMENT] (
    PaymentID INT IDENTITY(1,1) NOT NULL,
    ReservationID INT NOT NULL,
    PaymentDateTime DATETIME2(0) NOT NULL,
    PaymentAmount DECIMAL(12,2) NOT NULL,
    PaymentMethod NVARCHAR(15) NOT NULL,
    TransactionReference NVARCHAR(80) NOT NULL,
    PaymentStatus NVARCHAR(20) NOT NULL,
    CONSTRAINT PK_PAYMENT PRIMARY KEY (PaymentID),
    CONSTRAINT UQ_PAYMENT_ReservationID UNIQUE (ReservationID),
    CONSTRAINT UQ_PAYMENT_TransactionReference UNIQUE (TransactionReference),
    CONSTRAINT FK_PAYMENT_RESERVATION_ReservationID
        FOREIGN KEY (ReservationID) REFERENCES dbo.[RESERVATION] (ReservationID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_PAYMENT_PaymentMethod CHECK (PaymentMethod IN (N'CreditCard', N'DebitCard', N'BankTransfer')),
    CONSTRAINT CK_PAYMENT_PaymentStatus CHECK (PaymentStatus IN (N'Completed', N'PartiallyRefunded', N'Refunded')),
    CONSTRAINT CK_PAYMENT_PaymentAmount CHECK (PaymentAmount > 0)
);
GO

CREATE TABLE dbo.[REFUND] (
    RefundID INT IDENTITY(1,1) NOT NULL,
    TicketID INT NOT NULL,
    ReviewedByAdminID INT NULL,
    ApprovedByAdminID INT NULL,
    RequestDateTime DATETIME2(0) NOT NULL,
    RefundDateTime DATETIME2(0) NULL,
    RefundAmount DECIMAL(12,2) NOT NULL,
    RefundReason NVARCHAR(500) NOT NULL,
    RefundStatus NVARCHAR(12) NOT NULL,
    CONSTRAINT PK_REFUND PRIMARY KEY (RefundID),
    CONSTRAINT FK_REFUND_TICKET_TicketID
        FOREIGN KEY (TicketID) REFERENCES dbo.[TICKET] (TicketID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_REFUND_ADMIN_ReviewedByAdminID
        FOREIGN KEY (ReviewedByAdminID) REFERENCES dbo.[ADMIN] (UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_REFUND_ADMIN_ApprovedByAdminID
        FOREIGN KEY (ApprovedByAdminID) REFERENCES dbo.[ADMIN] (UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_REFUND_RefundStatus CHECK (RefundStatus IN (N'Pending', N'Approved', N'Rejected', N'Completed')),
    CONSTRAINT CK_REFUND_RefundAmount CHECK (RefundAmount > 0),
    CONSTRAINT CK_REFUND_RefundDate CHECK ((RefundStatus = N'Completed' AND RefundDateTime IS NOT NULL AND RefundDateTime >= RequestDateTime)
        OR (RefundStatus <> N'Completed' AND RefundDateTime IS NULL))
);
GO

CREATE TABLE dbo.[PRICING_RULE] (
    RuleID INT IDENTITY(1,1) NOT NULL,
    SessionID INT NOT NULL,
    RuleName NVARCHAR(100) NOT NULL,
    RuleType NVARCHAR(20) NOT NULL,
    ThresholdValue DECIMAL(10,2) NOT NULL,
    PriceMultiplier DECIMAL(8,4) NOT NULL,
    StartDateTime DATETIME2(0) NOT NULL,
    EndDateTime DATETIME2(0) NOT NULL,
    Priority INT NOT NULL,
    RuleStatus NVARCHAR(10) NOT NULL,
    CONSTRAINT PK_PRICING_RULE PRIMARY KEY (RuleID),
    CONSTRAINT FK_PRICING_RULE_EVENT_SESSION_SessionID
        FOREIGN KEY (SessionID) REFERENCES dbo.[EVENT_SESSION] (SessionID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_PRICING_RULE_RuleType CHECK (RuleType IN (N'OccupancyBased', N'TimeBased')),
    CONSTRAINT CK_PRICING_RULE_RuleStatus CHECK (RuleStatus IN (N'Active', N'Inactive')),
    CONSTRAINT CK_PRICING_RULE_ThresholdValue CHECK (ThresholdValue >= 0 AND (RuleType <> N'OccupancyBased' OR ThresholdValue <= 100)),
    CONSTRAINT CK_PRICING_RULE_PriceMultiplier CHECK (PriceMultiplier > 0),
    CONSTRAINT CK_PRICING_RULE_RulePeriod CHECK (EndDateTime > StartDateTime),
    CONSTRAINT CK_PRICING_RULE_Priority CHECK (Priority > 0)
);
GO

CREATE TABLE dbo.[COMMISSION] (
    CommissionID INT IDENTITY(1,1) NOT NULL,
    TicketID INT NOT NULL,
    OrganizerID INT NOT NULL,
    SettledByAdminID INT NULL,
    CommissionRate DECIMAL(5,2) NOT NULL,
    CommissionDateTime DATETIME2(0) NOT NULL,
    CommissionStatus NVARCHAR(12) NOT NULL,
    CONSTRAINT PK_COMMISSION PRIMARY KEY (CommissionID),
    CONSTRAINT UQ_COMMISSION_TicketID UNIQUE (TicketID),
    CONSTRAINT FK_COMMISSION_TICKET_TicketID
        FOREIGN KEY (TicketID) REFERENCES dbo.[TICKET] (TicketID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_COMMISSION_ORGANIZER_OrganizerID
        FOREIGN KEY (OrganizerID) REFERENCES dbo.[ORGANIZER] (UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT FK_COMMISSION_ADMIN_SettledByAdminID
        FOREIGN KEY (SettledByAdminID) REFERENCES dbo.[ADMIN] (UserID)
        ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT CK_COMMISSION_CommissionStatus CHECK (CommissionStatus IN (N'Pending', N'Settled', N'Cancelled')),
    CONSTRAINT CK_COMMISSION_CommissionRate CHECK (CommissionRate BETWEEN 0 AND 100)
);
GO

CREATE TABLE dbo.[AuditLog] (
    AuditID BIGINT IDENTITY(1,1) NOT NULL,
    TableName NVARCHAR(128) NOT NULL,
    RecordKey NVARCHAR(200) NOT NULL,
    OperationType NVARCHAR(10) NOT NULL,
    OldValues NVARCHAR(MAX) NULL,
    NewValues NVARCHAR(MAX) NULL,
    ChangedBy NVARCHAR(128) NOT NULL,
    ChangedAt DATETIME2(0) NOT NULL CONSTRAINT DF_AuditLog_ChangedAt DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_AuditLog PRIMARY KEY (AuditID),
    CONSTRAINT CK_AuditLog_OperationType CHECK (OperationType IN (N'INSERT', N'UPDATE', N'DELETE'))
);
GO

-- Each non-null ticket code identifies a single ticket.
CREATE UNIQUE NONCLUSTERED INDEX UX_TICKET_TicketCode
    ON dbo.TICKET (TicketCode) WHERE TicketCode IS NOT NULL;
GO

-- BR-14: only one active ticket per session seat.
CREATE UNIQUE NONCLUSTERED INDEX UX_TICKET_ActiveSessionSeat
    ON dbo.TICKET (SessionSeatID)
    WHERE TicketStatus IN (N'Reserved', N'Issued', N'Used');
GO
