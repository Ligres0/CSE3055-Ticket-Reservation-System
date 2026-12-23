SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_RegisterCustomer
    @FirstName NVARCHAR(50),
    @LastName NVARCHAR(50),
    @Email NVARCHAR(254),
    @PasswordHash NVARCHAR(255),
    @DateOfBirth DATE,
    @BillingStreet NVARCHAR(200),
    @BillingDistrict NVARCHAR(100),
    @BillingCity NVARCHAR(100),
    @BillingPostalCode NVARCHAR(10),
    @PreferredEventType NVARCHAR(10),
    @PhoneNumber NVARCHAR(20),
    @CustomerID INT OUTPUT,
    @ReferrerCustomerID INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @CustomerID = NULL;

    DECLARE @NewUserID INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NULLIF(TRIM(@FirstName), N'') IS NULL
           OR NULLIF(TRIM(@LastName), N'') IS NULL
           OR NULLIF(TRIM(@Email), N'') IS NULL
           OR NULLIF(TRIM(@PasswordHash), N'') IS NULL
           OR NULLIF(TRIM(@PhoneNumber), N'') IS NULL
           OR NULLIF(TRIM(@BillingStreet), N'') IS NULL
           OR NULLIF(TRIM(@BillingDistrict), N'') IS NULL
           OR NULLIF(TRIM(@BillingCity), N'') IS NULL
           OR NULLIF(TRIM(@BillingPostalCode), N'') IS NULL
        BEGIN
            THROW 50001, N'Required customer information is missing.', 1;
        END;

        SET @Email = TRIM(@Email);

        IF @Email NOT LIKE N'%_@_%._%'
           OR @Email LIKE N'% %'
           OR @Email LIKE N'%@%@%'
        BEGIN
            THROW 50002, N'Invalid email address.', 1;
        END;

        IF @DateOfBirth IS NULL
           OR @DateOfBirth > CONVERT(DATE, SYSUTCDATETIME())
        BEGIN
            THROW 50003, N'Invalid date of birth.', 1;
        END;

        IF @PreferredEventType IS NULL
           OR @PreferredEventType NOT IN (N'Concert', N'Theater', N'Both')
        BEGIN
            THROW 50004, N'Invalid preferred event type.', 1;
        END;

        IF EXISTS (
            SELECT 1
            FROM dbo.APP_USER WITH (UPDLOCK, HOLDLOCK)
            WHERE Email = @Email
        )
        BEGIN
            THROW 50005, N'Email address is already registered.', 1;
        END;

        INSERT INTO dbo.APP_USER
            (FirstName, LastName, Email, PasswordHash,
             AccountStatus, UserRole)
        VALUES
            (TRIM(@FirstName), TRIM(@LastName), @Email, @PasswordHash,
             N'Active', N'Customer');

        SET @NewUserID = CONVERT(INT, SCOPE_IDENTITY());

        IF @ReferrerCustomerID IS NOT NULL
           AND NOT EXISTS (
               SELECT 1
               FROM dbo.CUSTOMER
               WHERE UserID = @ReferrerCustomerID
           )
        BEGIN
            THROW 50006, N'Referring customer does not exist.', 1;
        END;

        INSERT INTO dbo.CUSTOMER
            (UserID, DateOfBirth, BillingStreet, BillingDistrict,
             BillingCity, BillingPostalCode, PreferredEventType,
             ReferrerCustomerID)
        VALUES
            (@NewUserID, @DateOfBirth, @BillingStreet, @BillingDistrict,
             @BillingCity, @BillingPostalCode, @PreferredEventType,
             @ReferrerCustomerID);

        INSERT INTO dbo.USER_PHONE (UserID, PhoneNumber)
        VALUES (@NewUserID, TRIM(@PhoneNumber));

        COMMIT TRANSACTION;

        SET @CustomerID = @NewUserID;

        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @CustomerID = NULL;

        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_VerifyOrganizer
    @AdminID INT,
    @OrganizerID INT,
    @Decision NVARCHAR(12)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Decision IS NULL
           OR @Decision NOT IN (N'Verified', N'Rejected')
        BEGIN
            THROW 50011, N'Invalid verification decision.', 1;
        END;

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.ADMIN a WITH (HOLDLOCK)
            JOIN dbo.APP_USER u WITH (HOLDLOCK) ON u.UserID = a.UserID
            WHERE a.UserID = @AdminID
              AND u.UserRole = N'Admin'
              AND u.AccountStatus = N'Active'
        )
        BEGIN
            THROW 50012, N'An active administrator is required.', 1;
        END;

        UPDATE o
        SET VerificationStatus = @Decision,
            VerifiedByAdminID = @AdminID
        FROM dbo.ORGANIZER o
        JOIN dbo.APP_USER u ON u.UserID = o.UserID
        WHERE o.UserID = @OrganizerID
          AND o.VerificationStatus = N'Pending'
          AND u.UserRole = N'Organizer'
          AND u.AccountStatus = N'Active';

        IF @@ROWCOUNT = 0
        BEGIN
            THROW 50013, N'No active pending organizer was found.', 1;
        END;

        COMMIT TRANSACTION;

        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_CreateEvent
    @OrganizerID INT,
    @GenreID INT,
    @EventName NVARCHAR(150),
    @EventDescription NVARCHAR(1000),
    @Duration INT,
    @BasePrice DECIMAL(12,2),
    @EventID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @EventID = NULL;

    DECLARE @NewEventID INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.ORGANIZER o WITH (HOLDLOCK)
            JOIN dbo.APP_USER u WITH (HOLDLOCK) ON u.UserID = o.UserID
            WHERE o.UserID = @OrganizerID
              AND o.VerificationStatus = N'Verified'
              AND u.UserRole = N'Organizer'
              AND u.AccountStatus = N'Active'
        )
        BEGIN
            THROW 50021, N'An active verified organizer is required.', 1;
        END;

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.[EVENT_GENRE] WITH (HOLDLOCK)
            WHERE GenreID = @GenreID
        )
        BEGIN
            THROW 50022, N'Event genre does not exist.', 1;
        END;

        IF NULLIF(TRIM(@EventName), N'') IS NULL
           OR NULLIF(TRIM(@EventDescription), N'') IS NULL
        BEGIN
            THROW 50023, N'Event name and description are required.', 1;
        END;

        IF @Duration IS NULL OR @Duration <= 0
           OR @BasePrice IS NULL OR @BasePrice < 0
        BEGIN
            THROW 50024, N'Invalid duration or base price.', 1;
        END;

        INSERT INTO dbo.[EVENT]
            (OrganizerID, GenreID, EventName, EventDescription,
             Duration, BasePrice, EventStatus)
        VALUES
            (@OrganizerID, @GenreID, TRIM(@EventName),
             TRIM(@EventDescription), @Duration, @BasePrice, N'Draft');

        SET @NewEventID = CONVERT(INT, SCOPE_IDENTITY());

        COMMIT TRANSACTION;

        SET @EventID = @NewEventID;

        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @EventID = NULL;

        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_CreateEventSession
    @ActorUserID INT,
    @EventID INT,
    @HallID INT,
    @StartDateTime DATETIME2(0),
    @SalesStartDateTime DATETIME2(0),
    @SalesEndDateTime DATETIME2(0),
    @SessionID INT OUTPUT,
    @CategoryLimitsJson NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

    SET @SessionID = NULL;

    DECLARE @ActorRole NVARCHAR(20),
            @OrganizerID INT,
            @VenueManagerID INT,
            @EventStatus NVARCHAR(12),
            @Duration INT,
            @EndDateTime DATETIME2(0),
            @NewSessionID INT;

    DECLARE @AvailableSeats TABLE (
        CategoryID INT PRIMARY KEY,
        SeatCount INT NOT NULL
    );

    DECLARE @CategoryLimits TABLE (
        CategoryID INT PRIMARY KEY,
        CategorySalesLimit INT NOT NULL
    );

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @ActorRole = UserRole
        FROM dbo.APP_USER
        WHERE UserID = @ActorUserID
          AND AccountStatus = N'Active';

        SELECT @VenueManagerID = v.VenueManagerID
        FROM dbo.HALL h WITH (UPDLOCK, HOLDLOCK)
        JOIN dbo.VENUE v ON v.VenueID = h.VenueID
        WHERE h.HallID = @HallID
          AND h.HallStatus = N'Active'
          AND v.VenueStatus = N'Active';

        IF @VenueManagerID IS NULL
            THROW 50031, N'An active hall and venue are required.', 1;

        SELECT @OrganizerID = e.OrganizerID,
               @EventStatus = e.EventStatus,
               @Duration = e.Duration
        FROM dbo.[EVENT] e WITH (UPDLOCK, HOLDLOCK)
        JOIN dbo.ORGANIZER o ON o.UserID = e.OrganizerID
        JOIN dbo.APP_USER u ON u.UserID = o.UserID
        WHERE e.EventID = @EventID
          AND e.EventStatus IN (N'Draft', N'Published')
          AND o.VerificationStatus = N'Verified'
          AND u.UserRole = N'Organizer'
          AND u.AccountStatus = N'Active';

        IF @OrganizerID IS NULL
            THROW 50032, N'No eligible event was found.', 1;

        IF @ActorRole IS NULL
           OR NOT (
               (@ActorRole = N'Organizer' AND @ActorUserID = @OrganizerID)
               OR
               (@ActorRole = N'VenueManager'
                AND @ActorUserID = @VenueManagerID
                AND @CategoryLimitsJson IS NULL
                AND @EventStatus = N'Published')
           )
            THROW 50033, N'You are not authorized to schedule this event.', 1;

        IF @StartDateTime IS NULL
           OR @SalesStartDateTime IS NULL
           OR @SalesEndDateTime IS NULL
           OR @StartDateTime <= SYSUTCDATETIME()
           OR @SalesStartDateTime >= @SalesEndDateTime
           OR @SalesEndDateTime > @StartDateTime
           OR @SalesEndDateTime <= SYSUTCDATETIME()
            THROW 50034, N'Invalid session or sales period.', 1;

        SET @EndDateTime = DATEADD(MINUTE, @Duration, @StartDateTime);

        IF EXISTS (
            SELECT 1
            FROM dbo.EVENT_SESSION
            WHERE HallID = @HallID
              AND SessionStatus <> N'Cancelled'
              AND StartDateTime < @EndDateTime
              AND EndDateTime > @StartDateTime
        )
            THROW 50035, N'The hall is already occupied during this period.', 1;

        INSERT INTO @AvailableSeats (CategoryID, SeatCount)
        SELECT CategoryID, COUNT(*)
        FROM dbo.SEAT
        WHERE HallID = @HallID
          AND SeatStatus = N'Active'
        GROUP BY CategoryID;

        IF @CategoryLimitsJson IS NULL
        BEGIN
            INSERT INTO @CategoryLimits (CategoryID, CategorySalesLimit)
            SELECT CategoryID, SeatCount
            FROM @AvailableSeats;
        END
        ELSE
        BEGIN
            IF ISJSON(@CategoryLimitsJson) <> 1
               OR LEFT(LTRIM(@CategoryLimitsJson), 1) <> N'['
                THROW 50036, N'Invalid category limits JSON array.', 1;

            IF EXISTS (
                SELECT JSON_VALUE([value], '$.CategoryID')
                FROM OPENJSON(@CategoryLimitsJson)
                GROUP BY JSON_VALUE([value], '$.CategoryID')
                HAVING COUNT(*) > 1
            )
                THROW 50038, N'Each seat category can be listed only once.', 1;

            INSERT INTO @CategoryLimits (CategoryID, CategorySalesLimit)
            SELECT CategoryID, CategorySalesLimit
            FROM OPENJSON(@CategoryLimitsJson)
            WITH (
                CategoryID INT '$.CategoryID',
                CategorySalesLimit INT '$.CategorySalesLimit'
            );
        END;

        IF NOT EXISTS (
            SELECT 1
            FROM @CategoryLimits
            WHERE CategorySalesLimit > 0
        )
        OR EXISTS (
            SELECT 1
            FROM @CategoryLimits l
            LEFT JOIN @AvailableSeats a ON a.CategoryID = l.CategoryID
            WHERE a.CategoryID IS NULL
               OR l.CategorySalesLimit < 0
               OR l.CategorySalesLimit > a.SeatCount
        )
            THROW 50037, N'Category sales limits exceed available capacity or no seats are offered.', 1;

        INSERT INTO dbo.EVENT_SESSION
            (EventID, HallID, StartDateTime, EndDateTime,
             SalesStartDateTime, SalesEndDateTime, SessionStatus)
        VALUES
            (@EventID, @HallID, @StartDateTime, @EndDateTime,
             @SalesStartDateTime, @SalesEndDateTime, N'Scheduled');

        SET @NewSessionID = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.SESSION_CATEGORY
            (SessionID, CategoryID, CategorySalesLimit)
        SELECT @NewSessionID, CategoryID, CategorySalesLimit
        FROM @CategoryLimits;

        INSERT INTO dbo.SESSION_SEAT
            (SessionID, SeatID, AvailabilityStatus)
        SELECT @NewSessionID, s.SeatID, N'Available'
        FROM dbo.SEAT s
        JOIN @CategoryLimits l ON l.CategoryID = s.CategoryID
        WHERE s.HallID = @HallID
          AND s.SeatStatus = N'Active'
          AND l.CategorySalesLimit > 0;

        IF @ActorRole = N'Organizer' AND @EventStatus = N'Draft'
        BEGIN
            UPDATE dbo.[EVENT]
            SET EventStatus = N'Published'
            WHERE EventID = @EventID;
        END;

        COMMIT TRANSACTION;

        SET @SessionID = @NewSessionID;

        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @SessionID = NULL;

        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_CreateReservation
    @CustomerID INT,
    @SessionSeatIDs NVARCHAR(MAX),
    @ReservationID INT OUTPUT,
    @TotalAmount DECIMAL(12,2) OUTPUT,
    @PackageID INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

    SET @ReservationID = NULL;
    SET @TotalAmount = NULL;

    DECLARE @Now DATETIME2(0), @Expires DATETIME2(0),
            @Discount DECIMAL(5,2) = 0, @PackageEnd DATETIME2(0),
            @NewID INT, @Amount DECIMAL(12,2), @SeatCount INT;

    DECLARE @Requested TABLE (SessionSeatID INT PRIMARY KEY);
    DECLARE @Seats TABLE (
        SessionSeatID INT PRIMARY KEY,
        SessionID INT NOT NULL,
        CategoryID INT NOT NULL,
        SalesEnd DATETIME2(0) NOT NULL,
        TicketPrice DECIMAL(12,2)
    );

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.CUSTOMER c
            JOIN dbo.APP_USER u ON u.UserID = c.UserID
            WHERE c.UserID = @CustomerID
              AND u.AccountStatus = N'Active' AND u.UserRole = N'Customer'
        )
            THROW 50041, N'An active customer is required.', 1;

        IF ISNULL(ISJSON(@SessionSeatIDs), 0) = 0 OR LEFT(LTRIM(@SessionSeatIDs), 1) <> N'['
            THROW 50042, N'Provide a JSON array of session seat IDs.', 1;

        INSERT INTO @Requested
        SELECT DISTINCT TRY_CONVERT(INT, [value])
        FROM OPENJSON(@SessionSeatIDs)
        WHERE [type] = 2 AND TRY_CONVERT(INT, [value]) > 0;

        SET @SeatCount = @@ROWCOUNT;

        IF @SeatCount = 0 OR @SeatCount <> (SELECT COUNT(*) FROM OPENJSON(@SessionSeatIDs))
            THROW 50042, N'Choose distinct positive session seat IDs.', 1;

        INSERT INTO @Seats (SessionSeatID, SessionID, CategoryID, SalesEnd)
        SELECT ss.SessionSeatID, ss.SessionID, s.CategoryID, es.SalesEndDateTime
        FROM @Requested r
        JOIN dbo.SESSION_SEAT ss WITH (UPDLOCK) ON ss.SessionSeatID = r.SessionSeatID
        JOIN dbo.EVENT_SESSION es ON es.SessionID = ss.SessionID
        JOIN dbo.[EVENT] e ON e.EventID = es.EventID
        JOIN dbo.SEAT s ON s.SeatID = ss.SeatID AND s.HallID = es.HallID
        JOIN dbo.HALL h ON h.HallID = es.HallID
        JOIN dbo.VENUE v ON v.VenueID = h.VenueID
        WHERE ss.AvailabilityStatus = N'Available' AND s.SeatStatus = N'Active'
          AND es.SessionStatus = N'Scheduled' AND e.EventStatus = N'Published'
          AND h.HallStatus = N'Active' AND v.VenueStatus = N'Active';

        IF @@ROWCOUNT <> @SeatCount
            THROW 50043, N'One or more selected seats are unavailable.', 1;

        IF EXISTS (
            SELECT 1
            FROM (
                SELECT SessionID, CategoryID, COUNT(*) AS RequestedCount
                FROM @Seats GROUP BY SessionID, CategoryID
            ) q
            LEFT JOIN dbo.SESSION_CATEGORY sc WITH (UPDLOCK)
              ON sc.SessionID = q.SessionID AND sc.CategoryID = q.CategoryID
            WHERE sc.CategoryID IS NULL OR sc.CategorySalesLimit < q.RequestedCount + (
                SELECT COUNT(*)
                FROM dbo.SESSION_SEAT ss
                JOIN dbo.SEAT s ON s.SeatID = ss.SeatID
                WHERE ss.SessionID = q.SessionID AND s.CategoryID = q.CategoryID
                  AND ss.AvailabilityStatus IN (N'Reserved', N'Sold')
            )
        )
            THROW 50044, N'The requested seats exceed the remaining category limit.', 1;

        SET @Now = SYSUTCDATETIME();

        IF EXISTS (
            SELECT 1 FROM @Seats s
            JOIN dbo.EVENT_SESSION es ON es.SessionID = s.SessionID
            WHERE @Now < es.SalesStartDateTime OR @Now >= s.SalesEnd
        )
            THROW 50045, N'Sales are closed for a selected session.', 1;

        IF @PackageID IS NULL
        BEGIN
            IF (SELECT COUNT(DISTINCT SessionID) FROM @Seats) <> 1
                THROW 50046, N'Select one session for a standard reservation.', 1;
        END
        ELSE
        BEGIN
            SELECT @Discount = DiscountRate, @PackageEnd = SalesEndDateTime
            FROM dbo.TICKET_PACKAGE
            WHERE PackageID = @PackageID AND PackageStatus = N'Active'
              AND @Now >= SalesStartDateTime AND @Now < SalesEndDateTime;

            IF @PackageEnd IS NULL OR @SeatCount < 2
               OR @SeatCount <> (SELECT COUNT(DISTINCT SessionID) FROM @Seats)
               OR @SeatCount <> (SELECT COUNT(*) FROM dbo.PACKAGE_EVENT WHERE PackageID = @PackageID)
               OR EXISTS (
                    SELECT SessionID FROM @Seats
                    EXCEPT
                    SELECT SessionID FROM dbo.PACKAGE_EVENT WHERE PackageID = @PackageID
               )
                THROW 50046, N'Select exactly one seat for each session in an active package.', 1;
        END;

        UPDATE @Seats
        SET TicketPrice = ROUND(dbo.fn_CalculateTicketPrice(SessionSeatID, @Now)
                                * (100.00 - @Discount) / 100.00, 2);

        SELECT @Amount = SUM(TicketPrice), @Expires = MIN(SalesEnd) FROM @Seats;

        IF @Amount IS NULL OR @Amount <= 0 OR EXISTS (SELECT 1 FROM @Seats WHERE TicketPrice IS NULL)
            THROW 50047, N'A valid positive reservation total is required.', 1;

        IF @PackageEnd < @Expires SET @Expires = @PackageEnd;
        IF DATEADD(MINUTE, 15, @Now) < @Expires SET @Expires = DATEADD(MINUTE, 15, @Now);

        INSERT INTO dbo.RESERVATION
            (CustomerID, ReservationDateTime, ExpirationDateTime, ReservationStatus, TotalAmount)
        VALUES (@CustomerID, @Now, @Expires, N'Pending', @Amount);

        SET @NewID = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.TICKET (ReservationID, SessionSeatID, PackageID, TicketPrice, TicketStatus)
        SELECT @NewID, SessionSeatID, @PackageID, TicketPrice, N'Reserved'
        FROM @Seats;

        UPDATE ss
        SET AvailabilityStatus = N'Reserved', LastUpdatedDateTime = @Now
        FROM dbo.SESSION_SEAT ss
        JOIN @Seats s ON s.SessionSeatID = ss.SessionSeatID
        WHERE ss.AvailabilityStatus = N'Available';

        IF @@ROWCOUNT <> @SeatCount OR @Expires <= SYSUTCDATETIME()
            THROW 50048, N'The requested hold could not be completed.', 1;

        COMMIT TRANSACTION;
        SET @ReservationID = @NewID;
        SET @TotalAmount = @Amount;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_CompletePayment
    @CustomerID INT,
    @ReservationID INT,
    @PaymentAmount DECIMAL(12,2),
    @PaymentMethod NVARCHAR(15),
    @TransactionReference NVARCHAR(80),
    @PaymentID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @PaymentID = NULL;

    DECLARE @Expires DATETIME2(0), @Now DATETIME2(0), @NewID INT,
            @Total DECIMAL(12,2), @TicketCount INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @Total = r.TotalAmount, @Expires = r.ExpirationDateTime
        FROM dbo.RESERVATION r WITH (UPDLOCK, HOLDLOCK)
        JOIN dbo.APP_USER u ON u.UserID = r.CustomerID
        WHERE r.ReservationID = @ReservationID AND r.CustomerID = @CustomerID
          AND r.ReservationStatus = N'Pending' AND u.AccountStatus = N'Active'
          AND u.UserRole = N'Customer';

        IF @Expires IS NULL
            THROW 50051, N'No pending reservation was found for this customer.', 1;

        IF @PaymentAmount IS NULL OR @PaymentAmount <= 0 OR @PaymentAmount <> @Total
           OR @PaymentMethod IS NULL OR @PaymentMethod NOT IN (N'CreditCard', N'DebitCard', N'BankTransfer')
           OR NULLIF(TRIM(@TransactionReference), N'') IS NULL
            THROW 50052, N'Invalid amount, payment method or reference.', 1;

        SELECT @TicketCount = COUNT(*)
        FROM dbo.TICKET WITH (UPDLOCK, HOLDLOCK)
        WHERE ReservationID = @ReservationID;

        IF @TicketCount = 0 OR @Total <> (
            SELECT SUM(TicketPrice) FROM dbo.TICKET WHERE ReservationID = @ReservationID
        ) OR EXISTS (
            SELECT 1 FROM dbo.TICKET t
            JOIN dbo.SESSION_SEAT ss WITH (UPDLOCK, HOLDLOCK) ON ss.SessionSeatID = t.SessionSeatID
            JOIN dbo.EVENT_SESSION es WITH (HOLDLOCK) ON es.SessionID = ss.SessionID
            JOIN dbo.[EVENT] e WITH (HOLDLOCK) ON e.EventID = es.EventID
            WHERE t.ReservationID = @ReservationID
              AND (t.TicketStatus <> N'Reserved' OR ss.AvailabilityStatus <> N'Reserved'
                   OR es.SessionStatus <> N'Scheduled' OR e.EventStatus <> N'Published')
        )
            THROW 50053, N'The held tickets or their prices are inconsistent.', 1;

        SET @Now = SYSUTCDATETIME();
        IF @Now >= @Expires
            THROW 50054, N'The reservation has expired.', 1;

        INSERT INTO dbo.PAYMENT
            (ReservationID, PaymentDateTime, PaymentAmount, PaymentMethod,
             TransactionReference, PaymentStatus)
        VALUES (@ReservationID, @Now, @Total, @PaymentMethod,
                TRIM(@TransactionReference), N'Completed');

        SET @NewID = CONVERT(INT, SCOPE_IDENTITY());

        UPDATE dbo.RESERVATION SET ReservationStatus = N'Confirmed'
        WHERE ReservationID = @ReservationID;

        UPDATE dbo.TICKET
        SET TicketCode = CONCAT(N'TKT-', CONVERT(NVARCHAR(36), NEWID())),
            IssueDateTime = @Now, TicketStatus = N'Issued'
        WHERE ReservationID = @ReservationID;

        UPDATE ss
        SET AvailabilityStatus = N'Sold', LastUpdatedDateTime = @Now
        FROM dbo.SESSION_SEAT ss
        JOIN dbo.TICKET t ON t.SessionSeatID = ss.SessionSeatID
        WHERE t.ReservationID = @ReservationID AND ss.AvailabilityStatus = N'Reserved';

        IF @@ROWCOUNT <> @TicketCount
            THROW 50055, N'Not all reserved seats could be sold.', 1;

        INSERT INTO dbo.COMMISSION
            (TicketID, OrganizerID, CommissionRate, CommissionDateTime, CommissionStatus)
        SELECT t.TicketID, e.OrganizerID, 10.00, @Now, N'Pending'
        FROM dbo.TICKET t
        JOIN dbo.SESSION_SEAT ss ON ss.SessionSeatID = t.SessionSeatID
        JOIN dbo.EVENT_SESSION es ON es.SessionID = ss.SessionID
        JOIN dbo.[EVENT] e ON e.EventID = es.EventID
        WHERE t.ReservationID = @ReservationID;

        COMMIT TRANSACTION;
        SET @PaymentID = @NewID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_ExpireReservations
    @ExpiredCount INT OUTPUT,
    @BatchSize INT = 500
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @ExpiredCount = 0;

    DECLARE @Now DATETIME2(0) = SYSUTCDATETIME(), @Count INT, @TicketCount INT;
    DECLARE @Expired TABLE (ReservationID INT PRIMARY KEY);
    DECLARE @Released TABLE (SessionSeatID INT PRIMARY KEY);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @BatchSize IS NULL OR @BatchSize < 1 OR @BatchSize > 5000
            THROW 50061, N'Batch size must be between 1 and 5000.', 1;

        INSERT INTO @Expired
        SELECT TOP (@BatchSize) r.ReservationID
        FROM dbo.RESERVATION r WITH (UPDLOCK, HOLDLOCK)
        WHERE r.ReservationStatus = N'Pending' AND r.ExpirationDateTime <= @Now
          AND NOT EXISTS (SELECT 1 FROM dbo.PAYMENT p WHERE p.ReservationID = r.ReservationID)
        ORDER BY r.ExpirationDateTime, r.ReservationID;

        SET @Count = @@ROWCOUNT;

        UPDATE r
        SET ReservationStatus = N'Expired'
        FROM dbo.RESERVATION r
        JOIN @Expired x ON x.ReservationID = r.ReservationID;

        UPDATE t
        SET TicketStatus = N'Cancelled'
        OUTPUT inserted.SessionSeatID INTO @Released (SessionSeatID)
        FROM dbo.TICKET t
        JOIN @Expired x ON x.ReservationID = t.ReservationID
        WHERE t.TicketStatus = N'Reserved';

        SET @TicketCount = @@ROWCOUNT;

        UPDATE ss
        SET AvailabilityStatus =
                CASE WHEN es.SessionStatus = N'Scheduled' AND e.EventStatus = N'Published'
                       AND @Now >= es.SalesStartDateTime AND @Now < es.SalesEndDateTime
                       AND s.SeatStatus = N'Active' AND h.HallStatus = N'Active'
                       AND v.VenueStatus = N'Active'
                     THEN N'Available' ELSE N'Blocked' END,
            LastUpdatedDateTime = @Now
        FROM dbo.SESSION_SEAT ss
        JOIN @Released x ON x.SessionSeatID = ss.SessionSeatID
        JOIN dbo.EVENT_SESSION es ON es.SessionID = ss.SessionID
        JOIN dbo.[EVENT] e ON e.EventID = es.EventID
        JOIN dbo.SEAT s ON s.SeatID = ss.SeatID
        JOIN dbo.HALL h ON h.HallID = es.HallID
        JOIN dbo.VENUE v ON v.VenueID = h.VenueID
        WHERE ss.AvailabilityStatus = N'Reserved';

        IF @@ROWCOUNT <> @TicketCount
            THROW 50062, N'A held seat does not match its reservation.', 1;

        COMMIT TRANSACTION;
        SET @ExpiredCount = @Count;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_RequestRefund
    @CustomerID INT,
    @TicketID INT,
    @RefundReason NVARCHAR(500),
    @RefundID INT OUTPUT,
    @RefundAmount DECIMAL(12,2) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @RefundID = NULL;

    DECLARE @Balance DECIMAL(12,2), @Start DATETIME2(0), @NewID INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NULLIF(TRIM(@RefundReason), N'') IS NULL
            THROW 50071, N'A refund reason is required.', 1;

        SELECT @Balance = t.TicketPrice, @Start = es.StartDateTime
        FROM dbo.TICKET t WITH (UPDLOCK, HOLDLOCK)
        JOIN dbo.RESERVATION r ON r.ReservationID = t.ReservationID
        JOIN dbo.APP_USER u ON u.UserID = r.CustomerID
        JOIN dbo.PAYMENT p ON p.ReservationID = r.ReservationID
        JOIN dbo.SESSION_SEAT ss ON ss.SessionSeatID = t.SessionSeatID
        JOIN dbo.EVENT_SESSION es WITH (HOLDLOCK) ON es.SessionID = ss.SessionID
        WHERE t.TicketID = @TicketID AND r.CustomerID = @CustomerID
          AND u.AccountStatus = N'Active' AND u.UserRole = N'Customer'
          AND t.TicketStatus = N'Issued' AND r.ReservationStatus = N'Confirmed'
          AND p.PaymentStatus IN (N'Completed', N'PartiallyRefunded');

        IF @Balance IS NULL OR @Start <= SYSUTCDATETIME()
            THROW 50072, N'No eligible paid ticket was found for this customer.', 1;

        IF EXISTS (
            SELECT 1 FROM dbo.REFUND WITH (UPDLOCK, HOLDLOCK)
            WHERE TicketID = @TicketID AND RefundStatus IN (N'Pending', N'Approved')
        )
            THROW 50073, N'This ticket already has an open refund request.', 1;

        SELECT @Balance = @Balance - COALESCE(CAST(SUM(RefundAmount) AS DECIMAL(12,2)), 0)
        FROM dbo.REFUND
        WHERE TicketID = @TicketID AND RefundStatus = N'Completed';

        SET @RefundAmount = COALESCE(@RefundAmount, @Balance);
        IF @RefundAmount <= 0 OR @RefundAmount > @Balance
            THROW 50074, N'Invalid refund amount for this ticket.', 1;

        INSERT INTO dbo.REFUND
            (TicketID, RequestDateTime, RefundAmount, RefundReason, RefundStatus)
        VALUES (@TicketID, SYSUTCDATETIME(), @RefundAmount, TRIM(@RefundReason), N'Pending');

        SET @NewID = CONVERT(INT, SCOPE_IDENTITY());
        COMMIT TRANSACTION;
        SET @RefundID = @NewID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_ProcessRefund
    @AdminID INT,
    @RefundID INT,
    @Decision NVARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @TicketID INT, @SessionSeatID INT, @ReservationID INT, @Now DATETIME2(0),
            @Status NVARCHAR(12), @Amount DECIMAL(12,2), @TicketPrice DECIMAL(12,2),
            @Paid DECIMAL(12,2), @TicketRefunded DECIMAL(12,2),
            @PaymentRefunded DECIMAL(12,2), @SessionStart DATETIME2(0);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Decision IS NULL OR @Decision NOT IN (N'Approve', N'Reject')
            THROW 50081, N'Choose Approve or Reject.', 1;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.ADMIN a
            JOIN dbo.APP_USER u ON u.UserID = a.UserID
            WHERE a.UserID = @AdminID AND u.UserRole = N'Admin' AND u.AccountStatus = N'Active'
        )
            THROW 50082, N'An active administrator is required.', 1;

        SELECT @TicketID = f.TicketID, @ReservationID = t.ReservationID
        FROM dbo.REFUND f
        JOIN dbo.TICKET t ON t.TicketID = f.TicketID
        WHERE f.RefundID = @RefundID;

        SELECT @Paid = PaymentAmount
        FROM dbo.PAYMENT WITH (UPDLOCK, HOLDLOCK)
        WHERE ReservationID = @ReservationID AND PaymentStatus IN (N'Completed', N'PartiallyRefunded');

        SELECT @SessionSeatID = t.SessionSeatID, @TicketPrice = t.TicketPrice,
               @SessionStart = es.StartDateTime
        FROM dbo.TICKET t WITH (UPDLOCK, HOLDLOCK)
        JOIN dbo.SESSION_SEAT ss ON ss.SessionSeatID = t.SessionSeatID
        JOIN dbo.EVENT_SESSION es WITH (HOLDLOCK) ON es.SessionID = ss.SessionID
        WHERE t.TicketID = @TicketID AND t.ReservationID = @ReservationID
          AND t.TicketStatus = N'Issued';

        SELECT @Status = RefundStatus, @Amount = RefundAmount
        FROM dbo.REFUND WITH (UPDLOCK, HOLDLOCK)
        WHERE RefundID = @RefundID AND TicketID = @TicketID
          AND RefundStatus IN (N'Pending', N'Approved');

        IF @Status IS NULL OR (@Decision = N'Reject' AND @Status <> N'Pending')
            THROW 50083, N'This request is missing or has already been processed.', 1;

        IF @Decision = N'Reject'
        BEGIN
            UPDATE dbo.REFUND
            SET ReviewedByAdminID = @AdminID, RefundStatus = N'Rejected'
            WHERE RefundID = @RefundID;
        END
        ELSE
        BEGIN
            SET @Now = SYSUTCDATETIME();
            IF @Paid IS NULL OR @TicketPrice IS NULL OR @SessionStart <= @Now
                THROW 50084, N'The payment or ticket is no longer refundable.', 1;

            SELECT @PaymentRefunded = COALESCE(SUM(f.RefundAmount), 0),
                   @TicketRefunded = COALESCE(SUM(CASE WHEN f.TicketID = @TicketID
                                                        THEN f.RefundAmount ELSE 0 END), 0)
            FROM dbo.REFUND f
            JOIN dbo.TICKET t ON t.TicketID = f.TicketID
            WHERE t.ReservationID = @ReservationID AND f.RefundStatus = N'Completed';

            IF @TicketRefunded + @Amount > @TicketPrice OR @PaymentRefunded + @Amount > @Paid
                THROW 50085, N'The refund exceeds the ticket or payment balance.', 1;

            UPDATE dbo.REFUND
            SET ReviewedByAdminID = COALESCE(ReviewedByAdminID, @AdminID),
                ApprovedByAdminID = COALESCE(ApprovedByAdminID, @AdminID),
                RefundStatus = N'Completed', RefundDateTime = @Now
            WHERE RefundID = @RefundID;

            UPDATE dbo.PAYMENT
            SET PaymentStatus = CASE WHEN @PaymentRefunded + @Amount = @Paid
                                     THEN N'Refunded' ELSE N'PartiallyRefunded' END
            WHERE ReservationID = @ReservationID;

            IF @TicketRefunded + @Amount = @TicketPrice
            BEGIN
                UPDATE dbo.TICKET SET TicketStatus = N'Refunded' WHERE TicketID = @TicketID;

                UPDATE dbo.COMMISSION SET CommissionStatus = N'Cancelled'
                WHERE TicketID = @TicketID;

                UPDATE ss
                SET AvailabilityStatus =
                        CASE WHEN es.SessionStatus = N'Scheduled' AND e.EventStatus = N'Published'
                               AND @Now >= es.SalesStartDateTime AND @Now < es.SalesEndDateTime
                               AND s.SeatStatus = N'Active' AND h.HallStatus = N'Active'
                               AND v.VenueStatus = N'Active'
                             THEN N'Available' ELSE N'Blocked' END,
                    LastUpdatedDateTime = @Now
                FROM dbo.SESSION_SEAT ss
                JOIN dbo.EVENT_SESSION es ON es.SessionID = ss.SessionID
                JOIN dbo.[EVENT] e ON e.EventID = es.EventID
                JOIN dbo.SEAT s ON s.SeatID = ss.SeatID
                JOIN dbo.HALL h ON h.HallID = es.HallID
                JOIN dbo.VENUE v ON v.VenueID = h.VenueID
                WHERE ss.SessionSeatID = @SessionSeatID AND ss.AvailabilityStatus = N'Sold';

                IF @@ROWCOUNT <> 1
                    THROW 50086, N'The seat no longer matches the issued ticket.', 1;
            END;
        END;

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_CreateTicketPackage
    @OrganizerID INT,
    @PackageName NVARCHAR(150),
    @PackageDescription NVARCHAR(500),
    @DiscountRate DECIMAL(5,2),
    @SalesStartDateTime DATETIME2(0),
    @SalesEndDateTime DATETIME2(0),
    @SessionIDs NVARCHAR(MAX),
    @PackageID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
    SET @PackageID = NULL;

    DECLARE @NewID INT, @Count INT;
    DECLARE @Sessions TABLE (SessionID INT PRIMARY KEY, DisplayOrder INT NOT NULL);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.ORGANIZER o
            JOIN dbo.APP_USER u ON u.UserID = o.UserID
            WHERE o.UserID = @OrganizerID AND o.VerificationStatus = N'Verified'
              AND u.UserRole = N'Organizer' AND u.AccountStatus = N'Active'
        )
            THROW 50091, N'An active verified organizer is required.', 1;

        IF NULLIF(TRIM(@PackageName), N'') IS NULL OR NULLIF(TRIM(@PackageDescription), N'') IS NULL
           OR @DiscountRate IS NULL OR @DiscountRate < 0 OR @DiscountRate >= 100
           OR @SalesStartDateTime IS NULL OR @SalesEndDateTime IS NULL
           OR @SalesStartDateTime >= @SalesEndDateTime OR @SalesEndDateTime <= SYSUTCDATETIME()
            THROW 50092, N'Invalid package details, sales period or discount.', 1;

        IF ISNULL(ISJSON(@SessionIDs), 0) = 0 OR LEFT(LTRIM(@SessionIDs), 1) <> N'['
            THROW 50093, N'Provide a JSON array of session IDs.', 1;

        INSERT INTO @Sessions (SessionID, DisplayOrder)
        SELECT TRY_CONVERT(INT, [value]), MIN(CONVERT(INT, [key])) + 1
        FROM OPENJSON(@SessionIDs)
        WHERE [type] = 2 AND TRY_CONVERT(INT, [value]) > 0
        GROUP BY TRY_CONVERT(INT, [value]);

        SET @Count = @@ROWCOUNT;

        IF @Count < 2 OR @Count <> (SELECT COUNT(*) FROM OPENJSON(@SessionIDs))
            THROW 50093, N'A package needs at least two distinct sessions.', 1;

        IF @Count <> (
            SELECT COUNT(*)
            FROM @Sessions s
            JOIN dbo.EVENT_SESSION es ON es.SessionID = s.SessionID
            JOIN dbo.[EVENT] e ON e.EventID = es.EventID
            WHERE e.OrganizerID = @OrganizerID AND e.EventStatus = N'Published'
              AND es.SessionStatus = N'Scheduled'
              AND @SalesStartDateTime >= es.SalesStartDateTime
              AND @SalesEndDateTime <= es.SalesEndDateTime
        )
            THROW 50094, N'All sessions must belong to the organizer and cover the package sales period.', 1;

        IF EXISTS (
            SELECT 1 FROM @Sessions a
            JOIN dbo.EVENT_SESSION x ON x.SessionID = a.SessionID
            JOIN @Sessions b ON b.SessionID > a.SessionID
            JOIN dbo.EVENT_SESSION y ON y.SessionID = b.SessionID
            WHERE x.StartDateTime < y.EndDateTime AND y.StartDateTime < x.EndDateTime
        )
            THROW 50095, N'Package sessions cannot overlap.', 1;

        INSERT INTO dbo.TICKET_PACKAGE
            (OrganizerID, PackageName, PackageDescription, DiscountRate,
             SalesStartDateTime, SalesEndDateTime, PackageStatus)
        VALUES (@OrganizerID, TRIM(@PackageName), TRIM(@PackageDescription), @DiscountRate,
                @SalesStartDateTime, @SalesEndDateTime, N'Inactive');

        SET @NewID = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.PACKAGE_EVENT (PackageID, SessionID, AddedDateTime, DisplayOrder)
        SELECT @NewID, SessionID, SYSUTCDATETIME(), DisplayOrder FROM @Sessions;

        UPDATE dbo.TICKET_PACKAGE SET PackageStatus = N'Active' WHERE PackageID = @NewID;

        COMMIT TRANSACTION;
        SET @PackageID = @NewID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SettleCommissions
    @AdminID INT,
    @OrganizerID INT,
    @SettledCount INT OUTPUT,
    @TotalCommission DECIMAL(19,2) OUTPUT,
    @CommissionRate DECIMAL(5,2) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @SettledCount = 0;
    SET @TotalCommission = 0;

    DECLARE @Settled TABLE (TicketID INT PRIMARY KEY, Rate DECIMAL(5,2) NOT NULL);
    DECLARE @Count INT, @Total DECIMAL(19,2);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.ADMIN a
            JOIN dbo.APP_USER u ON u.UserID = a.UserID
            WHERE a.UserID = @AdminID AND u.UserRole = N'Admin' AND u.AccountStatus = N'Active'
        )
            THROW 50101, N'An active administrator is required.', 1;

        IF @CommissionRate < 0 OR @CommissionRate > 100
            THROW 50102, N'Commission rate must be between 0 and 100.', 1;

        UPDATE c
        SET CommissionStatus = N'Settled', SettledByAdminID = @AdminID,
            CommissionRate = COALESCE(@CommissionRate, c.CommissionRate)
        OUTPUT inserted.TicketID, inserted.CommissionRate INTO @Settled (TicketID, Rate)
        FROM dbo.COMMISSION c
        JOIN dbo.TICKET t ON t.TicketID = c.TicketID
        JOIN dbo.PAYMENT p ON p.ReservationID = t.ReservationID
        JOIN dbo.SESSION_SEAT ss ON ss.SessionSeatID = t.SessionSeatID
        JOIN dbo.EVENT_SESSION es ON es.SessionID = ss.SessionID
        JOIN dbo.[EVENT] e ON e.EventID = es.EventID
        WHERE c.OrganizerID = @OrganizerID AND e.OrganizerID = @OrganizerID
          AND c.CommissionStatus = N'Pending' AND es.SessionStatus = N'Completed'
          AND es.EndDateTime <= SYSUTCDATETIME() AND t.TicketStatus IN (N'Used', N'Issued')
          AND p.PaymentStatus IN (N'Completed', N'PartiallyRefunded')
          AND NOT EXISTS (
              SELECT 1 FROM dbo.REFUND f WITH (HOLDLOCK)
              WHERE f.TicketID = c.TicketID AND f.RefundStatus IN (N'Pending', N'Approved')
          );

        SET @Count = @@ROWCOUNT;

        IF @Count = 0
            THROW 50103, N'No pending commissions are eligible for settlement.', 1;

        SELECT @Total = SUM(ROUND((t.TicketPrice - COALESCE(r.Amount, 0)) * s.Rate / 100.00, 2))
        FROM @Settled s
        JOIN dbo.TICKET t ON t.TicketID = s.TicketID
        OUTER APPLY (
            SELECT CAST(SUM(f.RefundAmount) AS DECIMAL(12,2)) AS Amount
            FROM dbo.REFUND f WHERE f.TicketID = t.TicketID AND f.RefundStatus = N'Completed'
        ) r;

        COMMIT TRANSACTION;
        SET @SettledCount = @Count;
        SET @TotalCommission = @Total;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SearchEventSessions
    @Keyword NVARCHAR(150) = NULL,
    @City NVARCHAR(100) = NULL,
    @EventType NVARCHAR(10) = NULL,
    @GenreID INT = NULL,
    @FromDateTime DATETIME2(0) = NULL,
    @ToDateTime DATETIME2(0) = NULL,
    @MaxPrice DECIMAL(12,2) = NULL,
    @SortBy NVARCHAR(12) = N'Date',
    @Direction NVARCHAR(4) = N'ASC',
    @PageNumber INT = 1,
    @PageSize INT = 20
AS
BEGIN
    SET NOCOUNT ON;

    IF @PageNumber IS NULL OR @PageNumber < 1 OR @PageSize IS NULL OR @PageSize NOT BETWEEN 1 AND 100
        THROW 50111, N'Invalid page number or page size.', 1;

    IF @SortBy IS NULL OR @SortBy NOT IN (N'Date', N'Price', N'Name')
       OR @Direction IS NULL OR @Direction NOT IN (N'ASC', N'DESC')
        THROW 50112, N'Invalid sort column or direction.', 1;

    IF @FromDateTime >= @ToDateTime OR @MaxPrice < 0
       OR @EventType NOT IN (N'Concert', N'Theater')
        THROW 50113, N'Invalid date range, maximum price or event type.', 1;

    DECLARE @Now DATETIME2(0) = SYSUTCDATETIME();
    DECLARE @Skip BIGINT = (CONVERT(BIGINT, @PageNumber) - 1) * @PageSize;

    SET @Keyword = NULLIF(TRIM(@Keyword), N'');
    SET @City = NULLIF(TRIM(@City), N'');

    SELECT es.SessionID, e.EventID, e.EventName, g.EventType, g.GenreName,
           v.City, v.VenueName, h.HallName, es.StartDateTime, es.EndDateTime,
           price.LowestPrice, COUNT_BIG(*) OVER () AS TotalMatches
    FROM dbo.EVENT_SESSION es
    JOIN dbo.[EVENT] e ON e.EventID = es.EventID
    JOIN dbo.EVENT_GENRE g ON g.GenreID = e.GenreID
    JOIN dbo.HALL h ON h.HallID = es.HallID
    JOIN dbo.VENUE v ON v.VenueID = h.VenueID
    CROSS APPLY (
        SELECT MIN(a.CurrentPrice) AS LowestPrice
        FROM dbo.fn_AvailableSessionSeats(es.SessionID, @Now) a
    ) price
    WHERE es.SessionStatus = N'Scheduled' AND e.EventStatus = N'Published'
      AND h.HallStatus = N'Active' AND v.VenueStatus = N'Active'
      AND @Now >= es.SalesStartDateTime AND @Now < es.SalesEndDateTime
      AND price.LowestPrice IS NOT NULL
      AND (@Keyword IS NULL OR CHARINDEX(@Keyword, e.EventName) > 0)
      AND (@City IS NULL OR v.City = @City)
      AND (@EventType IS NULL OR g.EventType = @EventType)
      AND (@GenreID IS NULL OR g.GenreID = @GenreID)
      AND (@FromDateTime IS NULL OR es.StartDateTime >= @FromDateTime)
      AND (@ToDateTime IS NULL OR es.StartDateTime < @ToDateTime)
      AND (@MaxPrice IS NULL OR price.LowestPrice <= @MaxPrice)
    ORDER BY
        CASE WHEN @SortBy = N'Date' AND @Direction = N'ASC' THEN es.StartDateTime END ASC,
        CASE WHEN @SortBy = N'Date' AND @Direction = N'DESC' THEN es.StartDateTime END DESC,
        CASE WHEN @SortBy = N'Price' AND @Direction = N'ASC' THEN price.LowestPrice END ASC,
        CASE WHEN @SortBy = N'Price' AND @Direction = N'DESC' THEN price.LowestPrice END DESC,
        CASE WHEN @SortBy = N'Name' AND @Direction = N'ASC' THEN e.EventName END ASC,
        CASE WHEN @SortBy = N'Name' AND @Direction = N'DESC' THEN e.EventName END DESC,
        es.SessionID
    OFFSET @Skip ROWS FETCH NEXT @PageSize ROWS ONLY;

    RETURN 0;
END;
GO

-- P13: returns the account that matches the e-mail; the application verifies the password hash.
CREATE OR ALTER PROCEDURE dbo.sp_GetLoginUser
    @Email NVARCHAR(254)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT UserID, FirstName, LastName, UserRole, PasswordHash
    FROM dbo.APP_USER
    WHERE Email = TRIM(@Email) AND AccountStatus = N'Active';
END;
GO

-- P14
CREATE OR ALTER PROCEDURE dbo.sp_UpdateEvent
    @ActorUserID INT,
    @EventID INT,
    @GenreID INT,
    @EventName NVARCHAR(150),
    @EventDescription NVARCHAR(1000),
    @Duration INT,
    @BasePrice DECIMAL(12,2)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.[EVENT] WITH (UPDLOCK, HOLDLOCK) WHERE EventID = @EventID)
            THROW 50301, N'Event not found.', 1;

        IF NOT (EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
                OR EXISTS (SELECT 1 FROM dbo.[EVENT] e
                           JOIN dbo.APP_USER u ON u.UserID = e.OrganizerID
                           WHERE e.EventID = @EventID AND e.OrganizerID = @ActorUserID
                             AND u.AccountStatus = N'Active'))
            THROW 50302, N'You are not authorized to change this event.', 1;

        IF EXISTS (SELECT 1 FROM dbo.[EVENT]
                   WHERE EventID = @EventID AND EventStatus IN (N'Cancelled', N'Completed'))
            THROW 50303, N'A cancelled or completed event cannot be changed.', 1;

        IF NULLIF(TRIM(@EventName), N'') IS NULL OR NULLIF(TRIM(@EventDescription), N'') IS NULL
           OR @Duration IS NULL OR @Duration <= 0 OR @BasePrice IS NULL OR @BasePrice < 0
           OR NOT EXISTS (SELECT 1 FROM dbo.EVENT_GENRE WHERE GenreID = @GenreID)
            THROW 50304, N'Invalid event details.', 1;

        UPDATE dbo.[EVENT]
        SET GenreID = @GenreID, EventName = TRIM(@EventName),
            EventDescription = TRIM(@EventDescription), Duration = @Duration, BasePrice = @BasePrice
        WHERE EventID = @EventID;

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P15
CREATE OR ALTER PROCEDURE dbo.sp_DeleteEvent
    @ActorUserID INT,
    @EventID INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.[EVENT] WITH (UPDLOCK, HOLDLOCK) WHERE EventID = @EventID)
            THROW 50311, N'Event not found.', 1;

        IF NOT (EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
                OR EXISTS (SELECT 1 FROM dbo.[EVENT] e
                           JOIN dbo.APP_USER u ON u.UserID = e.OrganizerID
                           WHERE e.EventID = @EventID AND e.OrganizerID = @ActorUserID
                             AND u.AccountStatus = N'Active'))
            THROW 50312, N'You are not authorized to change this event.', 1;

        IF EXISTS (SELECT 1 FROM dbo.[EVENT] WHERE EventID = @EventID AND EventStatus <> N'Draft')
           OR EXISTS (SELECT 1 FROM dbo.EVENT_SESSION WHERE EventID = @EventID)
            THROW 50313, N'Only a draft event without sessions can be deleted.', 1;

        DELETE FROM dbo.[EVENT] WHERE EventID = @EventID;

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P16
CREATE OR ALTER PROCEDURE dbo.sp_CreateVenue
    @ActorUserID INT,
    @VenueManagerID INT,
    @VenueName NVARCHAR(150),
    @Street NVARCHAR(200),
    @District NVARCHAR(100),
    @City NVARCHAR(100),
    @PostalCode NVARCHAR(10),
    @ContactPhone NVARCHAR(20),
    @VenueID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
            THROW 50321, N'An active administrator is required.', 1;

        IF NOT EXISTS (SELECT 1 FROM dbo.VENUE_MANAGER WHERE UserID = @VenueManagerID)
            THROW 50322, N'Venue manager not found.', 1;

        IF NULLIF(TRIM(@VenueName), N'') IS NULL OR NULLIF(TRIM(@Street), N'') IS NULL
           OR NULLIF(TRIM(@District), N'') IS NULL OR NULLIF(TRIM(@City), N'') IS NULL
           OR NULLIF(TRIM(@PostalCode), N'') IS NULL OR NULLIF(TRIM(@ContactPhone), N'') IS NULL
            THROW 50323, N'All venue fields are required.', 1;

        INSERT INTO dbo.VENUE (VenueManagerID, VenueName, Street, District, City, PostalCode, ContactPhone, VenueStatus)
        VALUES (@VenueManagerID, TRIM(@VenueName), TRIM(@Street), TRIM(@District), TRIM(@City),
                TRIM(@PostalCode), TRIM(@ContactPhone), N'Active');

        SET @VenueID = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P17
CREATE OR ALTER PROCEDURE dbo.sp_UpdateVenue
    @ActorUserID INT,
    @VenueID INT,
    @VenueName NVARCHAR(150),
    @Street NVARCHAR(200),
    @District NVARCHAR(100),
    @City NVARCHAR(100),
    @PostalCode NVARCHAR(10),
    @ContactPhone NVARCHAR(20),
    @VenueStatus NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT (EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
                OR EXISTS (SELECT 1 FROM dbo.VENUE v
                           JOIN dbo.APP_USER u ON u.UserID = v.VenueManagerID
                           WHERE v.VenueID = @VenueID AND v.VenueManagerID = @ActorUserID
                             AND u.AccountStatus = N'Active'))
            THROW 50331, N'You are not authorized to manage this venue.', 1;

        IF NULLIF(TRIM(@VenueName), N'') IS NULL OR NULLIF(TRIM(@Street), N'') IS NULL
           OR NULLIF(TRIM(@District), N'') IS NULL OR NULLIF(TRIM(@City), N'') IS NULL
           OR NULLIF(TRIM(@PostalCode), N'') IS NULL OR NULLIF(TRIM(@ContactPhone), N'') IS NULL
            THROW 50332, N'All venue fields are required.', 1;

        UPDATE dbo.VENUE
        SET VenueName = TRIM(@VenueName), Street = TRIM(@Street), District = TRIM(@District),
            City = TRIM(@City), PostalCode = TRIM(@PostalCode), ContactPhone = TRIM(@ContactPhone),
            VenueStatus = @VenueStatus
        WHERE VenueID = @VenueID;

        IF @@ROWCOUNT = 0
            THROW 50333, N'Venue not found.', 1;

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P18
CREATE OR ALTER PROCEDURE dbo.sp_DeleteVenue
    @ActorUserID INT,
    @VenueID INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
            THROW 50341, N'An active administrator is required.', 1;

        IF EXISTS (SELECT 1 FROM dbo.HALL WITH (UPDLOCK, HOLDLOCK) WHERE VenueID = @VenueID)
            THROW 50342, N'A venue that has halls cannot be deleted.', 1;

        DELETE FROM dbo.VENUE WHERE VenueID = @VenueID;

        IF @@ROWCOUNT = 0
            THROW 50343, N'Venue not found.', 1;

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P19
CREATE OR ALTER PROCEDURE dbo.sp_CreateHall
    @ActorUserID INT,
    @VenueID INT,
    @HallName NVARCHAR(100),
    @HallType NVARCHAR(15),
    @FloorNumber INT,
    @HallID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT (EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
                OR EXISTS (SELECT 1 FROM dbo.VENUE v
                           JOIN dbo.APP_USER u ON u.UserID = v.VenueManagerID
                           WHERE v.VenueID = @VenueID AND v.VenueManagerID = @ActorUserID
                             AND u.AccountStatus = N'Active'))
            THROW 50351, N'You are not authorized to manage this venue.', 1;

        IF NOT EXISTS (SELECT 1 FROM dbo.VENUE WHERE VenueID = @VenueID)
           OR NULLIF(TRIM(@HallName), N'') IS NULL OR @FloorNumber IS NULL
            THROW 50352, N'A venue, hall name and floor number are required.', 1;

        INSERT INTO dbo.HALL (VenueID, HallName, HallType, FloorNumber, HallStatus)
        VALUES (@VenueID, TRIM(@HallName), @HallType, @FloorNumber, N'Active');

        SET @HallID = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P20
CREATE OR ALTER PROCEDURE dbo.sp_UpdateHall
    @ActorUserID INT,
    @HallID INT,
    @HallName NVARCHAR(100),
    @HallType NVARCHAR(15),
    @FloorNumber INT,
    @HallStatus NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @VenueID INT = (SELECT VenueID FROM dbo.HALL WITH (UPDLOCK, HOLDLOCK) WHERE HallID = @HallID);

        IF @VenueID IS NULL
            THROW 50361, N'Hall not found.', 1;

        IF NOT (EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
                OR EXISTS (SELECT 1 FROM dbo.VENUE v
                           JOIN dbo.APP_USER u ON u.UserID = v.VenueManagerID
                           WHERE v.VenueID = @VenueID AND v.VenueManagerID = @ActorUserID
                             AND u.AccountStatus = N'Active'))
            THROW 50362, N'You are not authorized to manage this venue.', 1;

        IF NULLIF(TRIM(@HallName), N'') IS NULL OR @FloorNumber IS NULL
            THROW 50363, N'A hall name and floor number are required.', 1;

        UPDATE dbo.HALL
        SET HallName = TRIM(@HallName), HallType = @HallType,
            FloorNumber = @FloorNumber, HallStatus = @HallStatus
        WHERE HallID = @HallID;

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P21
CREATE OR ALTER PROCEDURE dbo.sp_DeleteHall
    @ActorUserID INT,
    @HallID INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @VenueID INT = (SELECT VenueID FROM dbo.HALL WITH (UPDLOCK, HOLDLOCK) WHERE HallID = @HallID);

        IF @VenueID IS NULL
            THROW 50371, N'Hall not found.', 1;

        IF NOT (EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
                OR EXISTS (SELECT 1 FROM dbo.VENUE v
                           JOIN dbo.APP_USER u ON u.UserID = v.VenueManagerID
                           WHERE v.VenueID = @VenueID AND v.VenueManagerID = @ActorUserID
                             AND u.AccountStatus = N'Active'))
            THROW 50372, N'You are not authorized to manage this venue.', 1;

        IF EXISTS (SELECT 1 FROM dbo.SEAT WHERE HallID = @HallID)
           OR EXISTS (SELECT 1 FROM dbo.EVENT_SESSION WHERE HallID = @HallID)
            THROW 50373, N'A hall with seats or sessions cannot be deleted.', 1;

        DELETE FROM dbo.HALL WHERE HallID = @HallID;

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P22
CREATE OR ALTER PROCEDURE dbo.sp_CreateSeatCategory
    @ActorUserID INT,
    @CategoryTier NVARCHAR(10),
    @CategoryName NVARCHAR(80),
    @CategoryDescription NVARCHAR(500),
    @PriceMultiplier DECIMAL(8,4),
    @CategoryID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
            THROW 50381, N'An active administrator is required.', 1;

        IF NULLIF(TRIM(@CategoryName), N'') IS NULL OR NULLIF(TRIM(@CategoryDescription), N'') IS NULL
           OR @PriceMultiplier IS NULL OR @PriceMultiplier <= 0
            THROW 50382, N'A name, description and positive price multiplier are required.', 1;

        IF EXISTS (SELECT 1 FROM dbo.SEAT_CATEGORY WITH (UPDLOCK, HOLDLOCK)
                   WHERE CategoryTier = @CategoryTier AND CategoryName = TRIM(@CategoryName))
            THROW 50383, N'This category already exists.', 1;

        INSERT INTO dbo.SEAT_CATEGORY (CategoryTier, CategoryName, CategoryDescription, PriceMultiplier)
        VALUES (@CategoryTier, TRIM(@CategoryName), TRIM(@CategoryDescription), @PriceMultiplier);

        SET @CategoryID = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P23
CREATE OR ALTER PROCEDURE dbo.sp_UpdateSeatCategory
    @ActorUserID INT,
    @CategoryID INT,
    @CategoryTier NVARCHAR(10),
    @CategoryName NVARCHAR(80),
    @CategoryDescription NVARCHAR(500),
    @PriceMultiplier DECIMAL(8,4)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
            THROW 50391, N'An active administrator is required.', 1;

        IF NULLIF(TRIM(@CategoryName), N'') IS NULL OR NULLIF(TRIM(@CategoryDescription), N'') IS NULL
           OR @PriceMultiplier IS NULL OR @PriceMultiplier <= 0
            THROW 50392, N'A name, description and positive price multiplier are required.', 1;

        IF EXISTS (SELECT 1 FROM dbo.SEAT_CATEGORY WITH (UPDLOCK, HOLDLOCK)
                   WHERE CategoryTier = @CategoryTier AND CategoryName = TRIM(@CategoryName) AND CategoryID <> @CategoryID)
            THROW 50393, N'This category already exists.', 1;

        UPDATE dbo.SEAT_CATEGORY
        SET CategoryTier = @CategoryTier, CategoryName = TRIM(@CategoryName),
            CategoryDescription = TRIM(@CategoryDescription), PriceMultiplier = @PriceMultiplier
        WHERE CategoryID = @CategoryID;

        IF @@ROWCOUNT = 0
            THROW 50394, N'Category not found.', 1;

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P24
CREATE OR ALTER PROCEDURE dbo.sp_DeleteSeatCategory
    @ActorUserID INT,
    @CategoryID INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.APP_USER
                       WHERE UserID = @ActorUserID AND UserRole = N'Admin' AND AccountStatus = N'Active')
            THROW 50401, N'An active administrator is required.', 1;

        IF EXISTS (SELECT 1 FROM dbo.SEAT WHERE CategoryID = @CategoryID)
           OR EXISTS (SELECT 1 FROM dbo.SESSION_CATEGORY WHERE CategoryID = @CategoryID)
            THROW 50402, N'A category that is in use cannot be deleted.', 1;

        DELETE FROM dbo.SEAT_CATEGORY WHERE CategoryID = @CategoryID;

        IF @@ROWCOUNT = 0
            THROW 50403, N'Category not found.', 1;

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

