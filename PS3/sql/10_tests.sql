SET NOCOUNT ON;
GO

PRINT '=== P1 sp_RegisterCustomer ===';
DECLARE @Customer INT, @Result INT, @UnusedID INT, @Price DECIMAL(12,2),
        @Hash NVARCHAR(255) = N'pbkdf2_sha256$600000$q6u1u3pVAhaEDwVFqeO5QQ==$N/h6p7r0Le9KBMiTca1YB0HYVGBTm1tMDmc5DySD0QY=';

SELECT COUNT(*) AS CustomersBefore FROM dbo.CUSTOMER;
EXEC @Result = dbo.sp_RegisterCustomer
    N'Derya', N'Duman', N'derya.duman@example.com', @Hash, '1998-03-12',
    N'Sanat Sokak 14', N'Kadıköy', N'İstanbul', N'34710', N'Concert',
    N'+905551402035', @Customer OUTPUT, 151;

SELECT @Result AS ReturnCode, c.UserID, u.Email, c.ReferrerCustomerID, p.PhoneNumber
FROM dbo.CUSTOMER c
JOIN dbo.APP_USER u ON u.UserID = c.UserID
JOIN dbo.USER_PHONE p ON p.UserID = c.UserID
WHERE c.UserID = @Customer;

BEGIN TRY
    EXEC dbo.sp_RegisterCustomer
        N'Emre', N'Sarp', N'emre.sarp@example.com', @Hash, '1997-05-09',
        N'Koru Sokak 5', N'Üsküdar', N'İstanbul', N'34662', N'Both',
        N'+905551402036', @UnusedID OUTPUT, -1;
    THROW 51001, N'P1 accepted an invalid referrer.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50006 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF EXISTS (SELECT 1 FROM dbo.APP_USER WHERE Email = N'emre.sarp@example.com')
    THROW 51001, N'P1 left a user behind after rollback.', 1;
SELECT COUNT(*) AS UsersLeftByFailedRegistration FROM dbo.APP_USER WHERE Email = N'emre.sarp@example.com';

PRINT '=== P2 sp_VerifyOrganizer ===';
DECLARE @Admin INT = 1, @Organizer INT = 136;
SELECT UserID, VerificationStatus FROM dbo.ORGANIZER WHERE UserID = @Organizer;
EXEC dbo.sp_VerifyOrganizer @Admin, @Organizer, N'Verified';
SELECT VerificationStatus, VerifiedByAdminID FROM dbo.ORGANIZER WHERE UserID = @Organizer;
BEGIN TRY
    EXEC dbo.sp_VerifyOrganizer @Admin, @Organizer, N'Rejected';
    THROW 51002, N'P2 changed a completed decision.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50013 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT VerificationStatus, VerifiedByAdminID FROM dbo.ORGANIZER WHERE UserID = @Organizer;

PRINT '=== P3 sp_CreateEvent ===';
DECLARE @Event INT, @Name NVARCHAR(150) = N'Kıyı Akustik Akşamı';
SELECT COUNT(*) AS EventsBefore FROM dbo.[EVENT] WHERE OrganizerID = @Organizer;
EXEC dbo.sp_CreateEvent @Organizer, 1, @Name, N'Akustik rock konseri', 90, 200.00, @Event OUTPUT;
SELECT EventID, EventName, EventStatus FROM dbo.[EVENT] WHERE EventID = @Event;
BEGIN TRY
    EXEC dbo.sp_CreateEvent @Organizer, 1, @Name, N'Akustik rock konseri', 0, 200.00, @UnusedID OUTPUT;
    THROW 51003, N'P3 accepted a zero duration.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50024 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT COUNT(*) AS EventsAfterFailure FROM dbo.[EVENT] WHERE OrganizerID = @Organizer;

PRINT '=== P4 sp_CreateEventSession ===';
DECLARE @Time DATETIME2(0) = SYSUTCDATETIME(), @First INT, @Second INT;
DECLARE @StartA DATETIME2(0) = DATEADD(DAY, 60, @Time),
        @StartB DATETIME2(0) = DATEADD(DAY, 62, @Time),
        @Open DATETIME2(0) = DATEADD(HOUR, -1, @Time),
        @Close DATETIME2(0) = DATEADD(DAY, 59, @Time),
        @Limits NVARCHAR(200) = N'[{"CategoryID":1,"CategorySalesLimit":2},{"CategoryID":5,"CategorySalesLimit":2}]';

SELECT COUNT(*) AS SessionsBefore FROM dbo.EVENT_SESSION WHERE EventID = @Event;
EXEC dbo.sp_CreateEventSession @Organizer, @Event, 1, @StartA, @Open, @Close, @First OUTPUT, @Limits;
EXEC dbo.sp_CreateEventSession @Organizer, @Event, 1, @StartB, @Open, @Close, @Second OUTPUT;
SELECT e.EventStatus, es.SessionID, es.StartDateTime, es.EndDateTime,
       (SELECT COUNT(*) FROM dbo.SESSION_SEAT ss WHERE ss.SessionID = es.SessionID) AS SeatCount,
       (SELECT SUM(CategorySalesLimit) FROM dbo.SESSION_CATEGORY sc WHERE sc.SessionID = es.SessionID) AS SalesLimit
FROM dbo.EVENT_SESSION es JOIN dbo.[EVENT] e ON e.EventID = es.EventID
WHERE es.EventID = @Event;
BEGIN TRY
    EXEC dbo.sp_CreateEventSession @Organizer, @Event, 1, @StartA, @Open, @Close, @UnusedID OUTPUT;
    THROW 51004, N'P4 accepted a conflicting session.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50035 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT COUNT(*) AS SessionsAfterFailure FROM dbo.EVENT_SESSION WHERE EventID = @Event;

PRINT '=== P5 sp_CreateReservation ===';
DECLARE @SeatA INT, @SeatB INT, @SeatC INT, @SeatD INT, @SeatE INT, @Reservation INT,
        @Seats NVARCHAR(100), @Single NVARCHAR(50), @Amount DECIMAL(12,2);
SELECT @SeatA = MAX(CASE WHEN ss.SessionID = @First AND s.SeatNo = 1 THEN ss.SessionSeatID ELSE 0 END),
       @SeatB = MAX(CASE WHEN ss.SessionID = @First AND s.SeatNo = 2 THEN ss.SessionSeatID ELSE 0 END),
       @SeatC = MAX(CASE WHEN ss.SessionID = @First AND s.SeatNo = 3 THEN ss.SessionSeatID ELSE 0 END),
       @SeatD = MAX(CASE WHEN ss.SessionID = @First AND s.SeatNo = 4 THEN ss.SessionSeatID ELSE 0 END),
       @SeatE = MAX(CASE WHEN ss.SessionID = @Second AND s.SeatNo = 4 THEN ss.SessionSeatID ELSE 0 END)
FROM dbo.SESSION_SEAT ss JOIN dbo.SEAT s ON s.SeatID = ss.SeatID
WHERE ss.SessionID IN (@First, @Second);

SET @Seats = CONCAT(N'[', @SeatA, N',', @SeatB, N']');
SET @Single = CONCAT(N'[', @SeatC, N']');
SELECT SessionSeatID, AvailabilityStatus FROM dbo.SESSION_SEAT WHERE SessionSeatID IN (@SeatA, @SeatB, @SeatC);
EXEC @Result = dbo.sp_CreateReservation @Customer, @Seats, @Reservation OUTPUT, @Amount OUTPUT;
SELECT @Result AS ReturnCode, @Reservation AS ReservationID, @Amount AS AgreedTotal,
       SessionSeatID, TicketStatus, TicketPrice FROM dbo.TICKET WHERE ReservationID = @Reservation;
IF @Amount IS NULL OR @Amount <> 1000.00 THROW 51005, N'P5 produced an unexpected agreed total.', 1;
BEGIN TRY
    EXEC dbo.sp_CreateReservation 151, @Seats, @UnusedID OUTPUT, @Price OUTPUT;
    THROW 51005, N'P5 accepted an occupied seat.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50043 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
BEGIN TRY
    EXEC dbo.sp_CreateReservation 151, @Single, @UnusedID OUTPUT, @Price OUTPUT;
    THROW 51005, N'P5 exceeded the category limit.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50044 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT SessionSeatID, AvailabilityStatus FROM dbo.SESSION_SEAT WHERE SessionSeatID IN (@SeatA, @SeatB, @SeatC);

PRINT '=== P6 sp_CompletePayment ===';
DECLARE @Payment INT, @Ticket INT;
SELECT ReservationID, ReservationStatus, TotalAmount FROM dbo.RESERVATION WHERE ReservationID = @Reservation;
BEGIN TRY
    EXEC dbo.sp_CompletePayment @Customer, @Reservation, 1.00, N'CreditCard', N'BANK-KIYI-4024', @UnusedID OUTPUT;
    THROW 51006, N'P6 accepted an incorrect payment amount.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50052 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT r.ReservationStatus, p.PaymentID FROM dbo.RESERVATION r
LEFT JOIN dbo.PAYMENT p ON p.ReservationID = r.ReservationID WHERE r.ReservationID = @Reservation;
EXEC dbo.sp_CompletePayment @Customer, @Reservation, @Amount, N'CreditCard', N'BANK-KIYI-4024', @Payment OUTPUT;
SELECT r.ReservationStatus, p.PaymentID, p.PaymentAmount, t.TicketCode, t.TicketStatus,
       ss.AvailabilityStatus, c.CommissionStatus
FROM dbo.RESERVATION r JOIN dbo.PAYMENT p ON p.ReservationID = r.ReservationID
JOIN dbo.TICKET t ON t.ReservationID = r.ReservationID
JOIN dbo.SESSION_SEAT ss ON ss.SessionSeatID = t.SessionSeatID
JOIN dbo.COMMISSION c ON c.TicketID = t.TicketID
WHERE p.PaymentID = @Payment;
SELECT @Ticket = TicketID FROM dbo.TICKET WHERE ReservationID = @Reservation AND SessionSeatID = @SeatA;

PRINT '=== P7 sp_ExpireReservations ===';
DECLARE @Expired INT;
SELECT ReservationStatus, COUNT(*) AS ReservationsBefore FROM dbo.RESERVATION GROUP BY ReservationStatus;
EXEC dbo.sp_ExpireReservations @Expired OUTPUT;
SELECT @Expired AS ExpiredNow;
SELECT r.ReservationStatus, t.TicketStatus, ss.AvailabilityStatus, COUNT(*) AS ReleasedTickets
FROM dbo.RESERVATION r JOIN dbo.TICKET t ON t.ReservationID = r.ReservationID
JOIN dbo.SESSION_SEAT ss ON ss.SessionSeatID = t.SessionSeatID
WHERE r.ReservationStatus = N'Expired'
GROUP BY r.ReservationStatus, t.TicketStatus, ss.AvailabilityStatus;
BEGIN TRY
    EXEC dbo.sp_ExpireReservations @Expired OUTPUT, 0;
    THROW 51007, N'P7 accepted an empty batch size.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50061 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT ReservationStatus, COUNT(*) AS ReservationsAfterFailure FROM dbo.RESERVATION GROUP BY ReservationStatus;

PRINT '=== P8 sp_RequestRefund ===';
DECLARE @Refund INT;
SELECT COUNT(*) AS RequestsBefore FROM dbo.REFUND WHERE TicketID = @Ticket;
EXEC dbo.sp_RequestRefund @Customer, @Ticket, N'Program değişikliği', @Refund OUTPUT;
SELECT RefundID, RefundAmount, RefundStatus FROM dbo.REFUND WHERE TicketID = @Ticket;
BEGIN TRY
    EXEC dbo.sp_RequestRefund @Customer, @Ticket, N'Katılım iptali', @UnusedID OUTPUT;
    THROW 51008, N'P8 accepted a second pending request.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50073 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT COUNT(*) AS RequestsAfterFailure FROM dbo.REFUND WHERE TicketID = @Ticket;

PRINT '=== P9 sp_ProcessRefund ===';
SELECT RefundStatus, RefundAmount FROM dbo.REFUND WHERE RefundID = @Refund;
EXEC dbo.sp_ProcessRefund @Admin, @Refund, N'Approve';
SELECT t.TicketID, t.TicketStatus, c.CommissionStatus, ss.AvailabilityStatus, p.PaymentStatus
FROM dbo.TICKET t JOIN dbo.COMMISSION c ON c.TicketID = t.TicketID
JOIN dbo.SESSION_SEAT ss ON ss.SessionSeatID = t.SessionSeatID
JOIN dbo.PAYMENT p ON p.ReservationID = t.ReservationID WHERE t.ReservationID = @Reservation;
BEGIN TRY
    EXEC dbo.sp_ProcessRefund @Admin, @Refund, N'Approve';
    THROW 51009, N'P9 processed a refund twice.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50083 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT RefundStatus, RefundAmount, ApprovedByAdminID FROM dbo.REFUND WHERE RefundID = @Refund;

PRINT '=== P10 sp_CreateTicketPackage ===';
DECLARE @Package INT, @Sessions NVARCHAR(100) = CONCAT(N'[', @First, N',', @Second, N']'),
        @Duplicate NVARCHAR(100) = CONCAT(N'[', @First, N',', @First, N']'),
        @PackageReservation INT, @PackageTotal DECIMAL(12,2);
SELECT COUNT(*) AS PackagesBefore FROM dbo.TICKET_PACKAGE WHERE OrganizerID = @Organizer;
EXEC dbo.sp_CreateTicketPackage @Organizer, N'Kıyı İkili Konser Paketi', N'İki akşam tek paket',
    10.00, @Open, @Close, @Sessions, @Package OUTPUT;
SELECT tp.PackageID, tp.DiscountRate, tp.PackageStatus, pe.SessionID, pe.DisplayOrder
FROM dbo.TICKET_PACKAGE tp JOIN dbo.PACKAGE_EVENT pe ON pe.PackageID = tp.PackageID
WHERE tp.PackageID = @Package ORDER BY pe.DisplayOrder;
BEGIN TRY
    EXEC dbo.sp_CreateTicketPackage @Organizer, N'Kıyı İkili Paket', N'İki akşam tek paket',
        10.00, @Open, @Close, @Duplicate, @UnusedID OUTPUT;
    THROW 51010, N'P10 accepted duplicate sessions.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50093 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT COUNT(*) AS PackagesAfterFailure FROM dbo.TICKET_PACKAGE WHERE OrganizerID = @Organizer;
SET @Seats = CONCAT(N'[', @SeatD, N',', @SeatE, N']');
EXEC dbo.sp_CreateReservation @Customer, @Seats, @PackageReservation OUTPUT, @PackageTotal OUTPUT, @Package;
IF @PackageTotal IS NULL OR @PackageTotal <> 648.00
    THROW 51010, N'The package discount was not applied correctly.', 1;
SELECT @PackageTotal AS DiscountedTotal, t.PackageID, t.SessionSeatID, t.TicketPrice
FROM dbo.TICKET t WHERE t.ReservationID = @PackageReservation;

PRINT '=== P11 sp_SettleCommissions ===';
DECLARE @Settled INT, @TotalCommission DECIMAL(19,2);
BEGIN TRANSACTION;
UPDATE dbo.COMMISSION SET CommissionStatus = N'Pending', SettledByAdminID = NULL
WHERE TicketID IN (1, 2) AND OrganizerID = 101;
SELECT TicketID, CommissionStatus, SettledByAdminID FROM dbo.COMMISSION WHERE TicketID IN (1, 2);
EXEC dbo.sp_SettleCommissions @Admin, 101, @Settled OUTPUT, @TotalCommission OUTPUT, 9.00;
IF @Settled <> 2 OR @TotalCommission <> 126.00
    THROW 51011, N'Unexpected commission settlement.', 1;
SELECT @Settled AS SettledCount, @TotalCommission AS TotalCommission;
SELECT TicketID, CommissionStatus, SettledByAdminID FROM dbo.COMMISSION WHERE TicketID IN (1, 2);
ROLLBACK TRANSACTION;
BEGIN TRY
    EXEC dbo.sp_SettleCommissions @Admin, 101, @Settled OUTPUT, @TotalCommission OUTPUT, 105.00;
    THROW 51011, N'P11 accepted an invalid commission rate.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50102 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT TicketID, CommissionRate, CommissionStatus FROM dbo.COMMISSION WHERE TicketID IN (1, 2);

PRINT '=== P12 sp_SearchEventSessions ===';
EXEC dbo.sp_SearchEventSessions @Keyword = @Name, @EventType = N'Concert',
    @SortBy = N'Price', @Direction = N'ASC', @PageNumber = 1, @PageSize = 1;
EXEC dbo.sp_SearchEventSessions @Keyword = @Name, @EventType = N'Concert',
    @SortBy = N'Price', @Direction = N'ASC', @PageNumber = 2, @PageSize = 1;
BEGIN TRY
    EXEC dbo.sp_SearchEventSessions @PageNumber = 0;
    THROW 51012, N'P12 accepted page zero.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50111 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51013, N'A procedure left a transaction open.', 1;
SET NOCOUNT OFF;
GO

SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

PRINT '=== T1 trg_Payment_Audit ===';
SELECT PaymentID, PaymentMethod FROM dbo.PAYMENT WHERE PaymentID IN (1, 2);
SELECT COUNT(*) AS AuditRowsBefore FROM dbo.AuditLog;
-- multi-row UPDATE
UPDATE dbo.PAYMENT
SET PaymentMethod = CASE WHEN PaymentMethod = N'BankTransfer' THEN N'CreditCard' ELSE N'BankTransfer' END
WHERE PaymentID IN (1, 2);
SELECT PaymentID, PaymentMethod FROM dbo.PAYMENT WHERE PaymentID IN (1, 2);
-- multi-row DELETE (rolled back to keep the sample data)
BEGIN TRANSACTION;
DELETE FROM dbo.PAYMENT WHERE PaymentID IN (1, 2);
SELECT RecordKey, OperationType, OldValues, NewValues, ChangedBy, ChangedAt
FROM dbo.AuditLog ORDER BY AuditID;
ROLLBACK TRANSACTION;
SELECT COUNT(*) AS AuditRowsAfter FROM dbo.AuditLog;
GO

PRINT '=== T2 trg_EventSession_NoOverlap ===';
BEGIN TRANSACTION;
SELECT COUNT(*) AS SessionsBefore FROM dbo.EVENT_SESSION WHERE HallID = 1;
INSERT INTO dbo.EVENT_SESSION
    (EventID, HallID, StartDateTime, EndDateTime, SalesStartDateTime, SalesEndDateTime, SessionStatus)
VALUES
    (1, 1, '2031-03-01T18:00:00', '2031-03-01T20:00:00', '2031-01-01T09:00:00', '2031-03-01T17:00:00', N'Scheduled'),
    (1, 1, '2031-03-02T18:00:00', '2031-03-02T20:00:00', '2031-01-01T09:00:00', '2031-03-02T17:00:00', N'Scheduled');
SELECT COUNT(*) AS SessionsAfter FROM dbo.EVENT_SESSION WHERE HallID = 1;
BEGIN TRY
    INSERT INTO dbo.EVENT_SESSION
        (EventID, HallID, StartDateTime, EndDateTime, SalesStartDateTime, SalesEndDateTime, SessionStatus)
    VALUES
        (1, 1, '2031-04-01T18:00:00', '2031-04-01T20:00:00', '2031-01-01T09:00:00', '2031-04-01T17:00:00', N'Scheduled'),
        (1, 1, '2031-04-01T19:00:00', '2031-04-01T21:00:00', '2031-01-01T09:00:00', '2031-04-01T18:00:00', N'Scheduled');
    THROW 51101, N'T2 accepted overlapping sessions.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50201 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
GO

PRINT '=== T3 trg_SessionSeat_SameHall ===';
DECLARE @Hall INT, @Session INT;
SELECT TOP (1) @Hall = HallID FROM dbo.SEAT GROUP BY HallID HAVING COUNT(*) >= 2 ORDER BY HallID;
BEGIN TRANSACTION;
INSERT INTO dbo.EVENT_SESSION
    (EventID, HallID, StartDateTime, EndDateTime, SalesStartDateTime, SalesEndDateTime, SessionStatus)
VALUES (1, @Hall, '2031-05-01T18:00:00', '2031-05-01T20:00:00', '2031-01-01T09:00:00', '2031-05-01T17:00:00', N'Scheduled');
SET @Session = SCOPE_IDENTITY();
SELECT COUNT(*) AS SessionSeatsBefore FROM dbo.SESSION_SEAT WHERE SessionID = @Session;
INSERT INTO dbo.SESSION_SEAT (SessionID, SeatID, AvailabilityStatus)
SELECT TOP (2) @Session, SeatID, N'Available' FROM dbo.SEAT WHERE HallID = @Hall ORDER BY SeatID;
SELECT COUNT(*) AS SessionSeatsAfter FROM dbo.SESSION_SEAT WHERE SessionID = @Session;
BEGIN TRY
    INSERT INTO dbo.SESSION_SEAT (SessionID, SeatID, AvailabilityStatus)
    SELECT TOP (2) @Session, SeatID, N'Available' FROM dbo.SEAT WHERE HallID <> @Hall ORDER BY SeatID;
    THROW 51102, N'T3 accepted a seat of another hall.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50202 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
GO

PRINT '=== T4 trg_Ticket_ReservationTotal ===';
DECLARE @Reservation INT, @Customer INT;
SELECT TOP (1) @Customer = UserID FROM dbo.CUSTOMER ORDER BY UserID;
BEGIN TRANSACTION;
INSERT INTO dbo.RESERVATION (CustomerID, ReservationDateTime, ExpirationDateTime, ReservationStatus)
VALUES (@Customer, '2031-01-01T10:00:00', '2031-01-01T10:15:00', N'Pending');
SET @Reservation = SCOPE_IDENTITY();
SELECT TotalAmount AS TotalBefore FROM dbo.RESERVATION WHERE ReservationID = @Reservation;
-- multi-row INSERT
INSERT INTO dbo.TICKET (ReservationID, SessionSeatID, TicketPrice, TicketStatus)
SELECT TOP (2) @Reservation, ss.SessionSeatID, 250.00, N'Reserved'
FROM dbo.SESSION_SEAT ss
WHERE ss.AvailabilityStatus = N'Available'
  AND NOT EXISTS (SELECT 1 FROM dbo.TICKET t
                  WHERE t.SessionSeatID = ss.SessionSeatID
                    AND t.TicketStatus IN (N'Reserved', N'Issued', N'Used'))
ORDER BY ss.SessionSeatID;
SELECT TotalAmount AS TotalAfterInsert FROM dbo.RESERVATION WHERE ReservationID = @Reservation;
IF (SELECT TotalAmount FROM dbo.RESERVATION WHERE ReservationID = @Reservation) <> 500.00
    THROW 51103, N'T4 did not add the ticket prices.', 1;
-- multi-row DELETE
DELETE FROM dbo.TICKET WHERE ReservationID = @Reservation;
SELECT TotalAmount AS TotalAfterDelete FROM dbo.RESERVATION WHERE ReservationID = @Reservation;
IF (SELECT TotalAmount FROM dbo.RESERVATION WHERE ReservationID = @Reservation) <> 0
    THROW 51103, N'T4 did not reset the total.', 1;
ROLLBACK TRANSACTION;
GO

PRINT '=== T5 trg_EventSession_SoftDelete ===';
BEGIN TRANSACTION;
INSERT INTO dbo.EVENT_SESSION
    (EventID, HallID, StartDateTime, EndDateTime, SalesStartDateTime, SalesEndDateTime, SessionStatus)
VALUES
    (1, 1, '2032-03-01T18:00:00', '2032-03-01T20:00:00', '2032-01-01T09:00:00', '2032-03-01T17:00:00', N'Scheduled'),
    (1, 1, '2032-03-02T18:00:00', '2032-03-02T20:00:00', '2032-01-01T09:00:00', '2032-03-02T17:00:00', N'Scheduled');
SELECT SessionID, SessionStatus FROM dbo.EVENT_SESSION WHERE StartDateTime >= '2032-01-01';
-- multi-row DELETE: the rows stay, their status becomes Cancelled
DELETE FROM dbo.EVENT_SESSION WHERE StartDateTime >= '2032-01-01';
SELECT SessionID, SessionStatus FROM dbo.EVENT_SESSION WHERE StartDateTime >= '2032-01-01';
BEGIN TRY
    DELETE FROM dbo.EVENT_SESSION
    WHERE SessionID IN (SELECT ss.SessionID
                        FROM dbo.SESSION_SEAT ss
                        JOIN dbo.TICKET t ON t.SessionSeatID = ss.SessionSeatID
                        WHERE t.TicketStatus = N'Issued');
    THROW 51104, N'T5 deleted a session with active tickets.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50203 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
SET NOCOUNT OFF;
GO
