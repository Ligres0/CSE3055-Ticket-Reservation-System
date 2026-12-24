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

SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

PRINT '=== P13 sp_GetLoginUser ===';
EXEC dbo.sp_GetLoginUser N'admin.001@example.com';
EXEC dbo.sp_GetLoginUser N'nobody@example.com';
GO

PRINT '=== P14 sp_UpdateEvent ===';
DECLARE @Organizer INT, @Genre INT, @Event INT;
SELECT TOP (1) @Organizer = o.UserID FROM dbo.ORGANIZER o JOIN dbo.APP_USER u ON u.UserID = o.UserID
WHERE o.VerificationStatus = N'Verified' AND u.AccountStatus = N'Active' ORDER BY o.UserID;
SELECT TOP (1) @Genre = GenreID FROM dbo.EVENT_GENRE ORDER BY GenreID;
EXEC dbo.sp_CreateEvent @Organizer, @Genre, N'Bahar Oda Konseri', N'Yaylı çalgılar dinletisi', 90, 300.00, @Event OUTPUT;
SELECT EventName, Duration, BasePrice FROM dbo.[EVENT] WHERE EventID = @Event;
EXEC dbo.sp_UpdateEvent @Organizer, @Event, @Genre, N'Bahar Oda Konseri (Yeni Program)', N'Yaylı çalgılar ve piyano', 100, 350.00;
SELECT EventName, Duration, BasePrice FROM dbo.[EVENT] WHERE EventID = @Event;
BEGIN TRY
    EXEC dbo.sp_UpdateEvent @Organizer, @Event, @Genre, N'Bahar', N'Metin', 0, 350.00;
    THROW 51200, N'P14 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50304 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT EventName, Duration, BasePrice FROM dbo.[EVENT] WHERE EventID = @Event;

PRINT '=== P15 sp_DeleteEvent ===';
DECLARE @Published INT = (SELECT TOP (1) EventID FROM dbo.[EVENT] WHERE EventStatus = N'Published' ORDER BY EventID);
BEGIN TRY
    EXEC dbo.sp_DeleteEvent 1, @Published;
    THROW 51200, N'P15 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50313 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT EventID, EventStatus FROM dbo.[EVENT] WHERE EventID IN (@Published, @Event);
EXEC dbo.sp_DeleteEvent @Organizer, @Event;
SELECT COUNT(*) AS DeletedEventRows FROM dbo.[EVENT] WHERE EventID = @Event;
GO

PRINT '=== P16 sp_CreateVenue ===';
DECLARE @Manager INT, @Venue INT, @Hall INT, @UsedHall INT, @UsedVenue INT;
SELECT TOP (1) @Manager = m.UserID FROM dbo.VENUE_MANAGER m JOIN dbo.APP_USER u ON u.UserID = m.UserID
WHERE u.AccountStatus = N'Active' ORDER BY m.UserID;
SELECT TOP (1) @UsedHall = s.HallID, @UsedVenue = h.VenueID
FROM dbo.SEAT s JOIN dbo.HALL h ON h.HallID = s.HallID ORDER BY s.HallID;
EXEC dbo.sp_CreateVenue 1, @Manager, N'Sahil Kültür Merkezi', N'Rıhtım Caddesi 12', N'Kadıköy', N'İstanbul', N'34710', N'+902165550101', @Venue OUTPUT;
SELECT VenueName, City, VenueStatus FROM dbo.VENUE WHERE VenueID = @Venue;
BEGIN TRY
    EXEC dbo.sp_CreateVenue @Manager, @Manager, N'A', N'B', N'C', N'D', N'E', N'F', @Venue OUTPUT;
    THROW 51200, N'P16 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50321 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

PRINT '=== P17 sp_UpdateVenue ===';
EXEC dbo.sp_UpdateVenue @Manager, @Venue, N'Sahil Sanat Merkezi', N'Rıhtım Caddesi 12', N'Kadıköy', N'İstanbul', N'34710', N'+902165550102', N'Active';
SELECT VenueName, ContactPhone FROM dbo.VENUE WHERE VenueID = @Venue;
BEGIN TRY
    EXEC dbo.sp_UpdateVenue @Manager, @Venue, N'', N'B', N'C', N'D', N'E', N'F', N'Active';
    THROW 51200, N'P17 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50332 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT VenueName, ContactPhone FROM dbo.VENUE WHERE VenueID = @Venue;

PRINT '=== P19 sp_CreateHall ===';
EXEC dbo.sp_CreateHall @Manager, @Venue, N'Deniz Salonu', N'Concert', 1, @Hall OUTPUT;
SELECT HallName, HallType, FloorNumber FROM dbo.HALL WHERE HallID = @Hall;
BEGIN TRY
    EXEC dbo.sp_CreateHall @Manager, @Venue, N'', N'Concert', 1, @Hall OUTPUT;
    THROW 51200, N'P19 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50352 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT COUNT(*) AS HallsInVenue FROM dbo.HALL WHERE VenueID = @Venue;
SELECT @Hall = HallID FROM dbo.HALL WHERE VenueID = @Venue;

PRINT '=== P20 sp_UpdateHall ===';
EXEC dbo.sp_UpdateHall @Manager, @Hall, N'Deniz Sahnesi', N'Multipurpose', 2, N'Active';
SELECT HallName, HallType, FloorNumber FROM dbo.HALL WHERE HallID = @Hall;
BEGIN TRY
    EXEC dbo.sp_UpdateHall @Manager, @Hall, N'', N'Concert', 1, N'Active';
    THROW 51200, N'P20 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50363 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT HallName, HallType, FloorNumber FROM dbo.HALL WHERE HallID = @Hall;

PRINT '=== P18 sp_DeleteVenue ===';
BEGIN TRY
    EXEC dbo.sp_DeleteVenue 1, @Venue;
    THROW 51200, N'P18 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50342 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT COUNT(*) AS VenueRows FROM dbo.VENUE WHERE VenueID = @Venue;

PRINT '=== P21 sp_DeleteHall ===';
BEGIN TRY
    EXEC dbo.sp_DeleteHall 1, @UsedHall;
    THROW 51200, N'P21 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50373 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT COUNT(*) AS UsedHallRows FROM dbo.HALL WHERE HallID = @UsedHall;
EXEC dbo.sp_DeleteHall @Manager, @Hall;
SELECT COUNT(*) AS DeletedHallRows FROM dbo.HALL WHERE HallID = @Hall;
EXEC dbo.sp_DeleteVenue 1, @Venue;
SELECT COUNT(*) AS DeletedVenueRows FROM dbo.VENUE WHERE VenueID = @Venue;
GO

PRINT '=== P22 sp_CreateSeatCategory ===';
DECLARE @Category INT, @Used INT = (SELECT TOP (1) CategoryID FROM dbo.SEAT ORDER BY CategoryID);
EXEC dbo.sp_CreateSeatCategory 1, N'Premium', N'Balkon Ön Sıra', N'Balkonun sahneye en yakın sırası', 1.4000, @Category OUTPUT;
SELECT CategoryDisplayName, PriceMultiplier FROM dbo.SEAT_CATEGORY WHERE CategoryID = @Category;
BEGIN TRY
    EXEC dbo.sp_CreateSeatCategory 1, N'Premium', N'Balkon Ön Sıra', N'Tekrar', 1.2000, @Category OUTPUT;
    THROW 51200, N'P22 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50383 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT @Category = CategoryID FROM dbo.SEAT_CATEGORY WHERE CategoryName = N'Balkon Ön Sıra';

PRINT '=== P23 sp_UpdateSeatCategory ===';
EXEC dbo.sp_UpdateSeatCategory 1, @Category, N'Premium', N'Balkon Ön Sıra', N'Güncellenen açıklama', 1.5000;
SELECT CategoryDescription, PriceMultiplier FROM dbo.SEAT_CATEGORY WHERE CategoryID = @Category;
BEGIN TRY
    EXEC dbo.sp_UpdateSeatCategory 1, @Category, N'Premium', N'Balkon Ön Sıra', N'Hata', 0;
    THROW 51200, N'P23 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50392 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
SELECT CategoryDescription, PriceMultiplier FROM dbo.SEAT_CATEGORY WHERE CategoryID = @Category;

PRINT '=== P24 sp_DeleteSeatCategory ===';
BEGIN TRY
    EXEC dbo.sp_DeleteSeatCategory 1, @Used;
    THROW 51200, N'P24 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50402 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
EXEC dbo.sp_DeleteSeatCategory 1, @Category;
SELECT COUNT(*) AS DeletedCategoryRows FROM dbo.SEAT_CATEGORY WHERE CategoryID = @Category;
IF @@TRANCOUNT <> 0 THROW 51201, N'A procedure left a transaction open.', 1;
GO

PRINT '=== P4 fix: cancelled session and repeated category ===';
DECLARE @Hall INT, @Event INT, @Organizer INT, @Session INT, @Category INT, @Json NVARCHAR(MAX);
SELECT TOP (1) @Hall = h.HallID FROM dbo.HALL h JOIN dbo.VENUE v ON v.VenueID = h.VenueID JOIN dbo.SEAT s ON s.HallID = h.HallID
WHERE h.HallStatus = N'Active' AND v.VenueStatus = N'Active' AND s.SeatStatus = N'Active' ORDER BY h.HallID;
SELECT TOP (1) @Event = e.EventID, @Organizer = e.OrganizerID FROM dbo.[EVENT] e
JOIN dbo.ORGANIZER o ON o.UserID = e.OrganizerID JOIN dbo.APP_USER u ON u.UserID = o.UserID
WHERE e.EventStatus = N'Published' AND o.VerificationStatus = N'Verified' AND u.AccountStatus = N'Active' ORDER BY e.EventID;
BEGIN TRANSACTION;
EXEC dbo.sp_CreateEventSession @Organizer, @Event, @Hall, '2033-01-01T18:00:00', '2032-12-01T09:00:00', '2032-12-31T09:00:00', @Session OUTPUT;
DELETE FROM dbo.EVENT_SESSION WHERE SessionID = @Session;
EXEC dbo.sp_CreateEventSession @Organizer, @Event, @Hall, '2033-01-01T18:00:00', '2032-12-01T09:00:00', '2032-12-31T09:00:00', @Session OUTPUT;
SELECT SessionStatus, COUNT(*) AS Sessions FROM dbo.EVENT_SESSION
WHERE HallID = @Hall AND StartDateTime = '2033-01-01T18:00:00' GROUP BY SessionStatus;
ROLLBACK TRANSACTION;
SELECT TOP (1) @Category = CategoryID FROM dbo.SEAT WHERE HallID = @Hall;
SET @Json = CONCAT(N'[{"CategoryID":', @Category, N',"CategorySalesLimit":1},{"CategoryID":', @Category, N',"CategorySalesLimit":1}]');
BEGIN TRY
    EXEC dbo.sp_CreateEventSession @Organizer, @Event, @Hall, '2034-01-01T18:00:00', '2033-12-01T09:00:00', '2033-12-31T09:00:00', @Session OUTPUT, @Json;
    THROW 51200, N'P4 accepted an invalid call.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50038 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
GO

PRINT '=== V9 vw_EventList ===';
SELECT TOP (10) * FROM dbo.vw_EventList;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_EventList;
GO

PRINT '=== V10 vw_VenueList ===';
SELECT TOP (10) * FROM dbo.vw_VenueList;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_VenueList;
GO

PRINT '=== V11 vw_HallList ===';
SELECT TOP (10) * FROM dbo.vw_HallList;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_HallList;
GO

PRINT '=== V12 vw_SeatCategoryList ===';
SELECT TOP (10) * FROM dbo.vw_SeatCategoryList;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_SeatCategoryList;
GO

PRINT '=== V13 vw_AuditLog ===';
SELECT TOP (10) * FROM dbo.vw_AuditLog;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_AuditLog;
GO

PRINT '=== V14 vw_CustomerTickets ===';
SELECT TOP (10) * FROM dbo.vw_CustomerTickets;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_CustomerTickets;
GO

PRINT '=== V15 vw_PendingRefunds ===';
SELECT TOP (10) * FROM dbo.vw_PendingRefunds;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_PendingRefunds;
GO

PRINT '=== V16 vw_PendingOrganizers ===';
SELECT TOP (10) * FROM dbo.vw_PendingOrganizers;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_PendingOrganizers;
GO
SET NOCOUNT OFF;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

PRINT '=== I1-I5 index definitions ===';
SELECT t.name AS TableName, i.name AS IndexName, i.has_filter
FROM sys.indexes i JOIN sys.tables t ON t.object_id = i.object_id
WHERE i.name IN (N'IX_EVENT_SESSION_HallID_StartDateTime', N'IX_RESERVATION_CustomerID',
                 N'IX_RESERVATION_Pending_Expiration', N'IX_TICKET_ReservationID', N'IX_EVENT_OrganizerID')
ORDER BY i.name;
GO

PRINT '=== I2 benchmark: customer reservation history ===';
ALTER INDEX IX_RESERVATION_CustomerID ON dbo.RESERVATION DISABLE;
GO
PRINT '--- BEFORE (index disabled) ---';
DECLARE @Customer INT = (SELECT MIN(CustomerID) FROM dbo.RESERVATION);
SET STATISTICS IO ON;
SELECT ReservationID, ReservationDateTime, ReservationStatus, TotalAmount
FROM dbo.RESERVATION
WHERE CustomerID = @Customer;
SET STATISTICS IO OFF;
GO
ALTER INDEX IX_RESERVATION_CustomerID ON dbo.RESERVATION REBUILD;
GO
PRINT '--- AFTER (index rebuilt) ---';
DECLARE @Customer INT = (SELECT MIN(CustomerID) FROM dbo.RESERVATION);
SET STATISTICS IO ON;
SELECT ReservationID, ReservationDateTime, ReservationStatus, TotalAmount
FROM dbo.RESERVATION
WHERE CustomerID = @Customer;
SET STATISTICS IO OFF;
GO

PRINT '=== I3 benchmark: expired pending reservations ===';
ALTER INDEX IX_RESERVATION_Pending_Expiration ON dbo.RESERVATION DISABLE;
GO
PRINT '--- BEFORE (index disabled) ---';
SET STATISTICS IO ON;
SELECT ReservationID, ExpirationDateTime
FROM dbo.RESERVATION
WHERE ReservationStatus = N'Pending' AND ExpirationDateTime <= SYSUTCDATETIME();
SET STATISTICS IO OFF;
GO
ALTER INDEX IX_RESERVATION_Pending_Expiration ON dbo.RESERVATION REBUILD;
GO
PRINT '--- AFTER (index rebuilt) ---';
SET STATISTICS IO ON;
SELECT ReservationID, ExpirationDateTime
FROM dbo.RESERVATION
WHERE ReservationStatus = N'Pending' AND ExpirationDateTime <= SYSUTCDATETIME();
SET STATISTICS IO OFF;
GO

PRINT '=== I4 benchmark: tickets of one reservation ===';
ALTER INDEX IX_TICKET_ReservationID ON dbo.TICKET DISABLE;
GO
PRINT '--- BEFORE (index disabled) ---';
DECLARE @Reservation INT = (SELECT MIN(ReservationID) FROM dbo.TICKET);
SET STATISTICS IO ON;
SELECT TicketID, TicketStatus, TicketPrice
FROM dbo.TICKET
WHERE ReservationID = @Reservation;
SET STATISTICS IO OFF;
GO
ALTER INDEX IX_TICKET_ReservationID ON dbo.TICKET REBUILD;
GO
PRINT '--- AFTER (index rebuilt) ---';
DECLARE @Reservation INT = (SELECT MIN(ReservationID) FROM dbo.TICKET);
SET STATISTICS IO ON;
SELECT TicketID, TicketStatus, TicketPrice
FROM dbo.TICKET
WHERE ReservationID = @Reservation;
SET STATISTICS IO OFF;
GO
SET NOCOUNT OFF;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

PRINT '=== R1 roles and permissions ===';
SELECT r.name AS RoleName, p.state_desc, p.permission_name, COUNT(*) AS Permissions
FROM sys.database_permissions p
JOIN sys.database_principals r ON r.principal_id = p.grantee_principal_id
WHERE r.name LIKE N'role[_]%'
GROUP BY r.name, p.state_desc, p.permission_name
ORDER BY r.name, p.state_desc, p.permission_name;

PRINT '--- demo_admin: allowed: masked customer view ---';
EXECUTE AS USER = N'demo_admin';
SELECT TOP (3) * FROM dbo.vw_CustomerSupport;
REVERT;

PRINT '--- demo_admin: denied: account table ---';
EXECUTE AS USER = N'demo_admin';
BEGIN TRY
    SELECT TOP (1) PasswordHash FROM dbo.APP_USER;
    THROW 51300, N'A denied action was allowed.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 229 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
REVERT;

PRINT '--- demo_organizer: allowed: event list ---';
EXECUTE AS USER = N'demo_organizer';
SELECT TOP (3) EventID, EventName, EventStatus FROM dbo.vw_EventList;
REVERT;

PRINT '--- demo_organizer: denied: sales ranking (revoked) ---';
EXECUTE AS USER = N'demo_organizer';
BEGIN TRY
    SELECT TOP (1) * FROM dbo.vw_EventSalesRanking;
    THROW 51300, N'A denied action was allowed.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 229 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
REVERT;

PRINT '--- demo_venue_manager: allowed: hall list ---';
EXECUTE AS USER = N'demo_venue_manager';
SELECT TOP (3) HallID, VenueName, HallName FROM dbo.vw_HallList;
REVERT;

PRINT '--- demo_venue_manager: denied: delete a seat category ---';
EXECUTE AS USER = N'demo_venue_manager';
BEGIN TRY
    EXEC dbo.sp_DeleteSeatCategory 1, 1;
    THROW 51300, N'A denied action was allowed.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 229 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
REVERT;

PRINT '--- demo_customer: allowed: search sessions through the procedure ---';
EXECUTE AS USER = N'demo_customer';
EXEC dbo.sp_SearchEventSessions @PageSize = 3;
REVERT;

PRINT '--- demo_customer: denied: verify an organizer ---';
EXECUTE AS USER = N'demo_customer';
BEGIN TRY
    EXEC dbo.sp_VerifyOrganizer 1, 1, N'Verified';
    THROW 51300, N'A denied action was allowed.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 229 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
REVERT;
IF USER_NAME() <> N'dbo' THROW 51301, N'A test did not REVERT.', 1;
SET NOCOUNT OFF;
GO

SET NOCOUNT ON;
GO
PRINT '=== F4 fn_CustomerTickets ===';
SELECT TOP (3) TicketID, TicketStatus, EventName, SeatLabel FROM dbo.fn_CustomerTickets(151);
SELECT (SELECT COUNT(*) FROM dbo.fn_CustomerTickets(151)) AS FunctionRows,
       (SELECT COUNT(*) FROM dbo.vw_CustomerTickets WHERE CustomerID = 151) AS ExpectedRows;
SELECT COUNT(*) AS UnknownCustomerRows FROM dbo.fn_CustomerTickets(-1);
GO

PRINT '=== V17 vw_GenreList ===';
SELECT TOP (10) * FROM dbo.vw_GenreList;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_GenreList;
GO

PRINT '=== R1 customer reads tickets only through F4 ===';
EXECUTE AS USER = N'demo_customer';
SELECT COUNT(*) AS OwnTickets FROM dbo.fn_CustomerTickets(151);
BEGIN TRY
    SELECT TOP (1) TicketCode FROM dbo.vw_CustomerTickets;
    THROW 51300, N'A denied action was allowed.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 229 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
REVERT;
SET NOCOUNT OFF;
GO

-- V1-V8, F1-F3 and C1-C6
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

PRINT '=== V1 vw_EventSalesRanking ===';
SELECT TOP (10) * FROM dbo.vw_EventSalesRanking ORDER BY EventType, SalesRank, EventID;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_EventSalesRanking;
GO

PRINT '=== V2 vw_OrganizerSalesTimeline ===';
SELECT TOP (10) * FROM dbo.vw_OrganizerSalesTimeline ORDER BY OrganizerID, IssueDateTime, TicketID;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_OrganizerSalesTimeline;
GO

PRINT '=== V3 vw_CityEventSales ===';
SELECT TOP (10) * FROM dbo.vw_CityEventSales ORDER BY City, EventType;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_CityEventSales;
GO

PRINT '=== V4 vw_SessionSalesSummary ===';
SELECT TOP (10) * FROM dbo.vw_SessionSalesSummary WITH (NOEXPAND) ORDER BY SessionID;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_SessionSalesSummary WITH (NOEXPAND);
GO

PRINT '=== V5 vw_CompletePackageCustomers ===';
SELECT TOP (10) * FROM dbo.vw_CompletePackageCustomers ORDER BY PackageID, CustomerID;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_CompletePackageCustomers;
GO

PRINT '=== V6 vw_CustomerSupport ===';
SELECT TOP (10) * FROM dbo.vw_CustomerSupport ORDER BY CustomerID;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_CustomerSupport;
GO

PRINT '=== V7 vw_CustomerReferralHierarchy ===';
SELECT TOP (10) * FROM dbo.vw_CustomerReferralHierarchy ORDER BY ReferralLevel DESC, CustomerID;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_CustomerReferralHierarchy;
GO

PRINT '=== V8 vw_SessionSeatAvailability ===';
SELECT TOP (10) * FROM dbo.vw_SessionSeatAvailability ORDER BY SessionID;
SELECT COUNT(*) AS TotalRows FROM dbo.vw_SessionSeatAvailability;
GO

PRINT '=== F1 fn_CalculateTicketPrice ===';
DECLARE @Now DATETIME2(0) = SYSUTCDATETIME();
SELECT TOP (5) ss.SessionSeatID, e.BasePrice, sc.PriceMultiplier AS CategoryMultiplier,
       dbo.fn_CalculateTicketPrice(ss.SessionSeatID, @Now) AS CurrentPrice
FROM dbo.SESSION_SEAT ss
JOIN dbo.EVENT_SESSION es ON es.SessionID = ss.SessionID
JOIN dbo.[EVENT] e ON e.EventID = es.EventID
JOIN dbo.SEAT s ON s.SeatID = ss.SeatID
JOIN dbo.SEAT_CATEGORY sc ON sc.CategoryID = s.CategoryID
WHERE es.SessionStatus = N'Scheduled'
ORDER BY ss.SessionSeatID;
SELECT dbo.fn_CalculateTicketPrice(-1, @Now) AS UnknownSeatPrice;
GO

PRINT '=== F2 fn_AvailableSessionSeats ===';
DECLARE @Now DATETIME2(0) = SYSUTCDATETIME(), @Session INT;
SELECT TOP (1) @Session = es.SessionID
FROM dbo.EVENT_SESSION es CROSS APPLY dbo.fn_AvailableSessionSeats(es.SessionID, @Now) a
ORDER BY es.SessionID;
SELECT @Session AS SessionID, SeatLabel, CategoryName, CurrentPrice
FROM dbo.fn_AvailableSessionSeats(@Session, @Now);
SELECT COUNT(*) AS CompletedSessionSeats
FROM dbo.EVENT_SESSION es CROSS APPLY dbo.fn_AvailableSessionSeats(es.SessionID, @Now) a
WHERE es.SessionStatus = N'Completed';
GO

PRINT '=== F3 fn_OrganizerRevenue ===';
SELECT * FROM dbo.fn_OrganizerRevenue(101) ORDER BY EventID;
SELECT * FROM dbo.fn_OrganizerRevenue(106) ORDER BY EventID;
GO

PRINT '=== C1 BR-14 one active ticket per session seat ===';
DECLARE @Seat INT, @Reservation INT;
SELECT TOP (1) @Seat = SessionSeatID, @Reservation = ReservationID
FROM dbo.TICKET WHERE TicketStatus = N'Issued' ORDER BY TicketID;
SELECT COUNT(*) AS ActiveTickets FROM dbo.TICKET WHERE SessionSeatID = @Seat AND TicketStatus IN (N'Reserved', N'Issued', N'Used');
BEGIN TRY
    INSERT INTO dbo.TICKET (ReservationID, SessionSeatID, TicketPrice, TicketStatus)
    VALUES (@Reservation, @Seat, 100, N'Reserved');
    THROW 51400, N'C1 accepted a violation.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 2601 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
SELECT COUNT(*) AS ActiveTickets FROM dbo.TICKET WHERE SessionSeatID = @Seat AND TicketStatus IN (N'Reserved', N'Issued', N'Used');
GO

PRINT '=== C2 BR-12 session must end after it starts ===';
DECLARE @Session INT = (SELECT MIN(SessionID) FROM dbo.EVENT_SESSION WHERE SessionStatus = N'Scheduled');
SELECT StartDateTime, EndDateTime FROM dbo.EVENT_SESSION WHERE SessionID = @Session;
BEGIN TRY
    UPDATE dbo.EVENT_SESSION SET EndDateTime = DATEADD(HOUR, -1, StartDateTime) WHERE SessionID = @Session;
    THROW 51400, N'C2 accepted a violation.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 547 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
SELECT StartDateTime, EndDateTime FROM dbo.EVENT_SESSION WHERE SessionID = @Session;
GO

PRINT '=== C3 BR-19 a customer cannot refer themselves ===';
SELECT UserID, ReferrerCustomerID FROM dbo.CUSTOMER WHERE UserID = 152;
BEGIN TRY
    UPDATE dbo.CUSTOMER SET ReferrerCustomerID = UserID WHERE UserID = 152;
    THROW 51400, N'C3 accepted a violation.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 547 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
SELECT UserID, ReferrerCustomerID FROM dbo.CUSTOMER WHERE UserID = 152;
GO

PRINT '=== C4 BR-15 payment before the reservation expires ===';
DECLARE @Now DATETIME2(0) = SYSUTCDATETIME(), @Seat INT, @Session INT, @Category INT,
        @Json NVARCHAR(MAX), @Reservation INT, @Total DECIMAL(12,2), @Payment INT;
SELECT TOP (1) @Seat = a.SessionSeatID, @Session = es.SessionID, @Category = s.CategoryID
FROM dbo.EVENT_SESSION es
CROSS APPLY dbo.fn_AvailableSessionSeats(es.SessionID, @Now) a
JOIN dbo.SESSION_SEAT ss ON ss.SessionSeatID = a.SessionSeatID
JOIN dbo.SEAT s ON s.SeatID = ss.SeatID
ORDER BY a.SessionSeatID;
SET @Json = CONCAT(N'[', @Seat, N']');
BEGIN TRANSACTION;
EXEC dbo.sp_CreateReservation 151, @Json, @Reservation OUTPUT, @Total OUTPUT;
UPDATE dbo.RESERVATION
SET ReservationDateTime = DATEADD(MINUTE, -30, @Now), ExpirationDateTime = DATEADD(MINUTE, -15, @Now)
WHERE ReservationID = @Reservation;
SELECT ReservationStatus, ExpirationDateTime FROM dbo.RESERVATION WHERE ReservationID = @Reservation;
BEGIN TRY
    EXEC dbo.sp_CompletePayment 151, @Reservation, @Total, N'CreditCard', N'TEST-C4-EXPIRED', @Payment OUTPUT;
    THROW 51400, N'C4 accepted a violation.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50054 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
SELECT COUNT(*) AS PaymentsCreated FROM dbo.PAYMENT WHERE TransactionReference = N'TEST-C4-EXPIRED';
GO

PRINT '=== C5 BR-26 category sales limit ===';
DECLARE @Now DATETIME2(0) = SYSUTCDATETIME(), @Seat INT, @Session INT, @Category INT,
        @Json NVARCHAR(MAX), @Reservation INT, @Total DECIMAL(12,2), @Payment INT;
SELECT TOP (1) @Seat = a.SessionSeatID, @Session = es.SessionID, @Category = s.CategoryID
FROM dbo.EVENT_SESSION es
CROSS APPLY dbo.fn_AvailableSessionSeats(es.SessionID, @Now) a
JOIN dbo.SESSION_SEAT ss ON ss.SessionSeatID = a.SessionSeatID
JOIN dbo.SEAT s ON s.SeatID = ss.SeatID
ORDER BY a.SessionSeatID;
SET @Json = CONCAT(N'[', @Seat, N']');
BEGIN TRANSACTION;
UPDATE dbo.SESSION_CATEGORY
SET CategorySalesLimit = (SELECT COUNT(*) FROM dbo.SESSION_SEAT ss JOIN dbo.SEAT s ON s.SeatID = ss.SeatID
                          WHERE ss.SessionID = @Session AND s.CategoryID = @Category
                            AND ss.AvailabilityStatus IN (N'Reserved', N'Sold'))
WHERE SessionID = @Session AND CategoryID = @Category;
SELECT AvailabilityStatus FROM dbo.SESSION_SEAT WHERE SessionSeatID = @Seat;
BEGIN TRY
    EXEC dbo.sp_CreateReservation 151, @Json, @Reservation OUTPUT, @Total OUTPUT;
    THROW 51400, N'C5 accepted a violation.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50044 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
SELECT AvailabilityStatus FROM dbo.SESSION_SEAT WHERE SessionSeatID = @Seat;
GO

PRINT '=== C6 BR-23 refund cannot exceed the ticket price ===';
DECLARE @Ticket INT, @Customer INT, @Amount DECIMAL(12,2), @Refund INT;
SELECT TOP (1) @Ticket = t.TicketID, @Customer = r.CustomerID, @Amount = t.TicketPrice + 1
FROM dbo.TICKET t
JOIN dbo.RESERVATION r ON r.ReservationID = t.ReservationID
JOIN dbo.PAYMENT p ON p.ReservationID = r.ReservationID
JOIN dbo.SESSION_SEAT ss ON ss.SessionSeatID = t.SessionSeatID
JOIN dbo.EVENT_SESSION es ON es.SessionID = ss.SessionID
WHERE t.TicketStatus = N'Issued' AND p.PaymentStatus = N'Completed'
  AND es.SessionStatus = N'Scheduled' AND es.StartDateTime > SYSUTCDATETIME()
  AND NOT EXISTS (SELECT 1 FROM dbo.REFUND f WHERE f.TicketID = t.TicketID)
ORDER BY t.TicketID;
SELECT @Ticket AS TicketID, COUNT(*) AS Refunds FROM dbo.REFUND WHERE TicketID = @Ticket;
BEGIN TRY
    EXEC dbo.sp_RequestRefund @Customer, @Ticket, N'Etkinliğe katılamayacağım', @Refund OUTPUT, @Amount;
    THROW 51400, N'C6 accepted a violation.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50074 THROW;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
SELECT @Ticket AS TicketID, COUNT(*) AS Refunds FROM dbo.REFUND WHERE TicketID = @Ticket;
GO
SET NOCOUNT OFF;
GO
