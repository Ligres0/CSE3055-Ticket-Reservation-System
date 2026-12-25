SET NOCOUNT ON;
SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NUMERIC_ROUNDABORT OFF;
IF DB_NAME() <> N'Stage6_150123003' THROW 51800, 'Use the isolated Stage6_150123003 database only.', 1;
IF EXISTS(SELECT 1 FROM dbo.[EVENT] WHERE EventName=N'Stage6 integration fixture')
    THROW 51800, 'Rebuild the isolated database before rerunning.', 1;
DECLARE @Event int, @Venue int, @Hall int, @Category int, @Bad int, @Draft int, @Session int,
 @OtherSession int, @Seat int, @Seat2 int, @Reservation int, @ExpiredReservation int, @Payment int,
 @Ticket int, @Refund int, @BadAmount decimal(12,2), @Amount decimal(12,2), @TempAmount decimal(12,2),
 @Count int, @Rows int, @Json nvarchar(max), @Now datetime2(0)=SYSDATETIME();
DECLARE @Open datetime2(0)=DATEADD(hour,-2,@Now), @Close datetime2(0)=DATEADD(day,60,@Now),
 @Start datetime2(0)=DATEADD(day,400,@Now), @NextStart datetime2(0)=DATEADD(day,402,@Now);

EXEC dbo.sp_CreateEvent 106,1,N'Stage6 CRUD draft',N'Integration test',90,200,@Draft OUTPUT;
IF NOT EXISTS(SELECT 1 FROM dbo.vw_EventList WHERE EventID=@Draft AND OrganizerID=106 AND EventStatus=N'Draft') THROW 51803, N'Event CREATE and V9 READ failed', 1;
PRINT N'PASS: Event CREATE and V9 READ';
BEGIN TRY
    EXEC dbo.sp_UpdateEvent 107,@Draft,1,N'Unauthorized',N'Invalid',100,300;
    THROW 51801, N'Event foreign owner edit: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50302 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_UpdateEvent 106,@Draft,1,N'Stage6 edited draft',N'Updated',100,250;
IF NOT EXISTS(SELECT 1 FROM dbo.vw_EventList WHERE EventID=@Draft AND EventName=N'Stage6 edited draft' AND Duration=100 AND BasePrice=250) THROW 51803, N'Event UPDATE and foreign owner rejection failed', 1;
PRINT N'PASS: Event UPDATE and foreign owner rejection';
BEGIN TRY
    EXEC dbo.sp_DeleteEvent 107,@Draft;
    THROW 51801, N'Event foreign owner deletion: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50312 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_DeleteEvent 106,@Draft;
IF EXISTS(SELECT 1 FROM dbo.vw_EventList WHERE EventID=@Draft) THROW 51803, N'Event DELETE failed', 1;
PRINT N'PASS: Event DELETE';
EXEC dbo.sp_CreateVenue 1,51,N'Stage6 venue',N'Test street',N'Test district',N'Istanbul',N'34000',N'5550001000',@Venue OUTPUT;
IF NOT EXISTS(SELECT 1 FROM dbo.vw_VenueList WHERE VenueID=@Venue AND VenueManagerID=51) THROW 51803, N'Venue CREATE and V10 READ failed', 1;
PRINT N'PASS: Venue CREATE and V10 READ';
BEGIN TRY
    EXEC dbo.sp_UpdateVenue 52,@Venue,N'Foreign',N'Street',N'District',N'City',N'34000',N'5550001000',N'Active';
    THROW 51801, N'Venue forbidden update: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50331 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_UpdateVenue 51,@Venue,N'Stage6 edited venue',N'Test street',N'Test district',N'Istanbul',N'34000',N'5550001001',N'Active';
IF NOT EXISTS(SELECT 1 FROM dbo.vw_VenueList WHERE VenueID=@Venue AND VenueName=N'Stage6 edited venue' AND ContactPhone=N'5550001001') THROW 51803, N'Venue UPDATE and foreign owner rejection failed', 1;
PRINT N'PASS: Venue UPDATE and foreign owner rejection';
BEGIN TRY
    EXEC dbo.sp_CreateHall 52,@Venue,N'Foreign hall',N'Concert',0,@Bad OUTPUT;
    THROW 51801, N'Hall foreign owner create: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50351 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_CreateHall 51,@Venue,N'Stage6 hall',N'Concert',0,@Hall OUTPUT;
IF NOT EXISTS(SELECT 1 FROM dbo.vw_HallList WHERE HallID=@Hall AND VenueID=@Venue AND VenueManagerID=51) THROW 51803, N'Hall CREATE and V11 READ failed', 1;
PRINT N'PASS: Hall CREATE and V11 READ';
BEGIN TRY
    EXEC dbo.sp_UpdateHall 52,@Hall,N'Foreign',N'Theater',1,N'Active';
    THROW 51801, N'Hall foreign owner edit: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50362 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_UpdateHall 51,@Hall,N'Stage6 edited hall',N'Multipurpose',2,N'Active';
IF NOT EXISTS(SELECT 1 FROM dbo.vw_HallList WHERE HallID=@Hall AND HallName=N'Stage6 edited hall' AND FloorNumber=2 AND HallType=N'Multipurpose') THROW 51803, N'Hall UPDATE and foreign owner rejection failed', 1;
PRINT N'PASS: Hall UPDATE and foreign owner rejection';
BEGIN TRY
    EXEC dbo.sp_DeleteVenue 1,@Venue;
    THROW 51801, N'Venue protected delete: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50342 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
BEGIN TRY
    EXEC dbo.sp_DeleteHall 52,@Hall;
    THROW 51801, N'Hall foreign owner delete: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50372 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_DeleteHall 51,@Hall;
IF EXISTS(SELECT 1 FROM dbo.vw_HallList WHERE HallID=@Hall) THROW 51803, N'Hall DELETE failed', 1;
PRINT N'PASS: Hall DELETE';
BEGIN TRY
    EXEC dbo.sp_DeleteVenue 51,@Venue;
    THROW 51801, N'Venue non-admin delete: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50341 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_DeleteVenue 1,@Venue;
IF EXISTS(SELECT 1 FROM dbo.vw_VenueList WHERE VenueID=@Venue) THROW 51803, N'Venue DELETE, protected and forbidden deletion failed', 1;
PRINT N'PASS: Venue DELETE, protected and forbidden deletion';
BEGIN TRY
    EXEC dbo.sp_CreateSeatCategory 51,N'Standard',N'Stage6 invalid',N'Test',1,@Bad OUTPUT;
    THROW 51801, N'Category forbidden insert: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50381 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_CreateSeatCategory 1,N'Standard',N'Stage6 category',N'Test',1.2,@Category OUTPUT;
IF NOT EXISTS(SELECT 1 FROM dbo.vw_SeatCategoryList WHERE CategoryID=@Category AND PriceMultiplier=1.2) THROW 51803, N'Category CREATE and V12 READ failed', 1;
PRINT N'PASS: Category CREATE and V12 READ';
BEGIN TRY
    EXEC dbo.sp_UpdateSeatCategory 1,@Category,N'Standard',N'Stage6 category',N'Test',0;
    THROW 51801, N'Category invalid update: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50392 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_UpdateSeatCategory 1,@Category,N'Standard',N'Stage6 updated category',N'Test',1.4;
IF NOT EXISTS(SELECT 1 FROM dbo.vw_SeatCategoryList WHERE CategoryID=@Category AND PriceMultiplier=1.4 AND CategoryName=N'Stage6 updated category') THROW 51803, N'Category UPDATE failed', 1;
PRINT N'PASS: Category UPDATE';
BEGIN TRY
    EXEC dbo.sp_DeleteSeatCategory 51,@Category;
    THROW 51801, N'Category forbidden delete: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50401 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_DeleteSeatCategory 1,@Category;
IF EXISTS(SELECT 1 FROM dbo.vw_SeatCategoryList WHERE CategoryID=@Category) THROW 51803, N'Category DELETE failed', 1;
PRINT N'PASS: Category DELETE';
EXEC dbo.sp_CreateEvent 106,1,N'Stage6 integration fixture',N'Integration test',90,200,@Event OUTPUT;
BEGIN TRY
    EXEC dbo.sp_CreateEventSession 107,@Event,1,@Start,@Open,@Close,@Bad OUTPUT;
    THROW 51801, N'P4 foreign organizer: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50033 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
BEGIN TRY
    EXEC dbo.sp_CreateEventSession 106,@Event,1,@Start,@Open,@Close,@Bad OUTPUT,N'[{"CategoryID":1,"CategorySalesLimit":999999}]';
    THROW 51801, N'P4 excessive category capacity: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50037 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
IF EXISTS(SELECT 1 FROM dbo.EVENT_SESSION WHERE EventID=@Event) OR NOT EXISTS(SELECT 1 FROM dbo.[EVENT] WHERE EventID=@Event AND EventStatus=N'Draft') THROW 51803, N'P4 failed creation leaves draft and no sessions failed', 1;
PRINT N'PASS: P4 failed creation leaves draft and no sessions';
EXEC dbo.sp_CreateEventSession 106,@Event,1,@Start,@Open,@Close,@Session OUTPUT;
EXEC dbo.sp_CreateEventSession 106,@Event,1,@NextStart,@Open,@Close,@OtherSession OUTPUT;
SELECT @Rows=COUNT(*) FROM dbo.SESSION_SEAT WHERE SessionID IN (@Session,@OtherSession);
BEGIN TRY
    EXEC dbo.sp_CreateEventSession 106,@Event,1,@Start,@Open,@Close,@Bad OUTPUT;
    THROW 51801, N'P4 overlap: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50035 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
IF (SELECT COUNT(*) FROM dbo.EVENT_SESSION WHERE EventID=@Event)<>2 OR (SELECT COUNT(*) FROM dbo.SESSION_SEAT WHERE SessionID IN (@Session,@OtherSession))<>@Rows OR @Rows=0 OR NOT EXISTS(SELECT 1 FROM dbo.[EVENT] WHERE EventID=@Event AND EventStatus=N'Published') THROW 51803, N'P3/P4 publish, seats, overlap rollback failed', 1;
PRINT N'PASS: P3/P4 publish, seats, overlap rollback';
BEGIN TRY
    EXEC dbo.sp_DeleteEvent 106,@Event;
    THROW 51801, N'Published event deletion: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50313 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
IF NOT EXISTS(SELECT 1 FROM dbo.[EVENT] WHERE EventID=@Event) THROW 51803, N'Published event protected failed', 1;
PRINT N'PASS: Published event protected';
CREATE TABLE #Search (SessionID int, EventID int, EventName nvarchar(150), EventType nvarchar(10), GenreName nvarchar(100), City nvarchar(100), VenueName nvarchar(150), HallName nvarchar(100), StartDateTime datetime2(0), EndDateTime datetime2(0), LowestPrice decimal(12,2), TotalMatches bigint);
INSERT #Search EXEC dbo.sp_SearchEventSessions @Keyword=N'Stage6 integration fixture',@SortBy=N'Date',@Direction=N'ASC',@PageNumber=1,@PageSize=1;
IF (SELECT COUNT(*) FROM #Search)<>1 OR NOT EXISTS(SELECT 1 FROM #Search WHERE SessionID=@Session AND TotalMatches=2) THROW 51803, N'P12 filter, ascending order and page 1 failed', 1;
PRINT N'PASS: P12 filter, ascending order and page 1';
TRUNCATE TABLE #Search;
INSERT #Search EXEC dbo.sp_SearchEventSessions @Keyword=N'Stage6 integration fixture',@SortBy=N'Date',@Direction=N'ASC',@PageNumber=2,@PageSize=1;
IF (SELECT COUNT(*) FROM #Search)<>1 OR NOT EXISTS(SELECT 1 FROM #Search WHERE SessionID=@OtherSession AND TotalMatches=2) THROW 51803, N'P12 page 2 failed', 1;
PRINT N'PASS: P12 page 2';
TRUNCATE TABLE #Search;
INSERT #Search EXEC dbo.sp_SearchEventSessions @Keyword=N'Stage6 integration fixture',@SortBy=N'Date',@Direction=N'DESC',@PageSize=1;
IF NOT EXISTS(SELECT 1 FROM #Search WHERE SessionID=@OtherSession) THROW 51803, N'P12 descending sort failed', 1;
PRINT N'PASS: P12 descending sort';
-- F2 alone may return seats for an inactive hall; the web seat screen now checks P12 too.
UPDATE dbo.HALL SET HallStatus=N'UnderMaintenance' WHERE HallID=1;
TRUNCATE TABLE #Search;
INSERT #Search EXEC dbo.sp_SearchEventSessions @Keyword=N'Stage6 integration fixture',@PageSize=100;
IF EXISTS(SELECT 1 FROM #Search) THROW 51803, 'P12 returned a closed hall', 1;
IF NOT EXISTS(SELECT 1 FROM dbo.fn_AvailableSessionSeats(@Session,SYSDATETIME()))
    THROW 51803, 'Expected original F2 to return individually available seats during maintenance', 1;
UPDATE dbo.HALL SET HallStatus=N'Active' WHERE HallID=1;
PRINT N'PASS: P12 removes closed halls even when F2 still offers seats (seat page guard)';

SELECT @Seat=MIN(SessionSeatID) FROM dbo.fn_AvailableSessionSeats(@Session,SYSDATETIME());
SET @Json=CONCAT(N'[',@Seat,N']');
EXEC dbo.sp_CreateReservation 151,@Json,@Reservation OUTPUT,@Amount OUTPUT;
SELECT @Count=COUNT(*) FROM dbo.RESERVATION;
BEGIN TRY
    EXEC dbo.sp_CreateReservation 152,@Json,@Bad OUTPUT,@BadAmount OUTPUT;
    THROW 51801, N'P5 second customer same seat: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50043 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
IF (SELECT COUNT(*) FROM dbo.RESERVATION)<>@Count OR (SELECT COUNT(*) FROM dbo.TICKET WHERE ReservationID=@Reservation AND TicketStatus=N'Reserved')<>1 OR NOT EXISTS(SELECT 1 FROM dbo.SESSION_SEAT WHERE SessionSeatID=@Seat AND AvailabilityStatus=N'Reserved') THROW 51803, N'P5 second reservation rollback failed', 1;
PRINT N'PASS: P5 second reservation rollback';
BEGIN TRY
    EXEC dbo.sp_CompletePayment 152,@Reservation,@Amount,N'CreditCard',N'S6-FOREIGN',@Bad OUTPUT;
    THROW 51801, N'P6 foreign customer payment: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50051 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
BEGIN TRY
    EXEC dbo.sp_CompletePayment 151,@Reservation,0.01,N'CreditCard',N'S6-WRONG',@Bad OUTPUT;
    THROW 51801, N'P6 wrong amount: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50052 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
IF EXISTS(SELECT 1 FROM dbo.PAYMENT WHERE ReservationID=@Reservation) OR NOT EXISTS(SELECT 1 FROM dbo.RESERVATION WHERE ReservationID=@Reservation AND ReservationStatus=N'Pending') OR NOT EXISTS(SELECT 1 FROM dbo.SESSION_SEAT WHERE SessionSeatID=@Seat AND AvailabilityStatus=N'Reserved') THROW 51803, N'P6 failed payment preserves pending reservation and hold failed', 1;
PRINT N'PASS: P6 failed payment preserves pending reservation and hold';
EXEC dbo.sp_CompletePayment 151,@Reservation,@Amount,N'CreditCard',N'S6-OK',@Payment OUTPUT;
SELECT @Ticket=TicketID FROM dbo.TICKET WHERE ReservationID=@Reservation;
BEGIN TRY
    EXEC dbo.sp_CompletePayment 151,@Reservation,@Amount,N'CreditCard',N'S6-REPEAT',@Bad OUTPUT;
    THROW 51801, N'P6 repeat payment: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50051 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
IF (SELECT COUNT(*) FROM dbo.PAYMENT WHERE ReservationID=@Reservation)<>1 OR NOT EXISTS(SELECT 1 FROM dbo.RESERVATION WHERE ReservationID=@Reservation AND ReservationStatus=N'Confirmed') OR NOT EXISTS(SELECT 1 FROM dbo.TICKET WHERE TicketID=@Ticket AND TicketStatus=N'Issued' AND TicketCode IS NOT NULL) OR NOT EXISTS(SELECT 1 FROM dbo.SESSION_SEAT WHERE SessionSeatID=@Seat AND AvailabilityStatus=N'Sold') OR NOT EXISTS(SELECT 1 FROM dbo.COMMISSION WHERE TicketID=@Ticket AND CommissionStatus=N'Pending') THROW 51803, N'P6 payment, issued ticket, sold seat, commission, duplicate rollback failed', 1;
PRINT N'PASS: P6 payment, issued ticket, sold seat, commission, duplicate rollback';
IF NOT EXISTS(SELECT 1 FROM dbo.fn_CustomerTickets(151) WHERE TicketID=@Ticket) OR EXISTS(SELECT 1 FROM dbo.fn_CustomerTickets(152) WHERE TicketID=@Ticket) THROW 51803, N'F4 customer ownership failed', 1;
PRINT N'PASS: F4 customer ownership';
BEGIN TRY
    EXEC dbo.sp_RequestRefund 152,@Ticket,N'Foreign',@Bad OUTPUT;
    THROW 51801, N'P8 foreign ticket refund: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50072 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
EXEC dbo.sp_RequestRefund 151,@Ticket,N'Stage6 request',@Refund OUTPUT;
BEGIN TRY
    EXEC dbo.sp_RequestRefund 151,@Ticket,N'Duplicate',@Bad OUTPUT;
    THROW 51801, N'P8 duplicate pending refund: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50073 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
BEGIN TRY
    EXEC dbo.sp_ProcessRefund 151,@Refund,N'Approve';
    THROW 51801, N'P9 non-admin decision: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50082 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
IF (SELECT COUNT(*) FROM dbo.REFUND WHERE TicketID=@Ticket)<>1 OR NOT EXISTS(SELECT 1 FROM dbo.REFUND WHERE RefundID=@Refund AND RefundStatus=N'Pending') OR NOT EXISTS(SELECT 1 FROM dbo.TICKET WHERE TicketID=@Ticket AND TicketStatus=N'Issued') THROW 51803, N'P8/P9 failed attempts preserve one pending refund and issued ticket failed', 1;
PRINT N'PASS: P8/P9 failed attempts preserve one pending refund and issued ticket';
EXEC dbo.sp_ProcessRefund 1,@Refund,N'Reject';
IF NOT EXISTS(SELECT 1 FROM dbo.REFUND WHERE RefundID=@Refund AND RefundStatus=N'Rejected') OR NOT EXISTS(SELECT 1 FROM dbo.TICKET WHERE TicketID=@Ticket AND TicketStatus=N'Issued') OR NOT EXISTS(SELECT 1 FROM dbo.PAYMENT WHERE PaymentID=@Payment AND PaymentStatus=N'Completed') THROW 51803, N'P9 rejection leaves paid ticket unchanged failed', 1;
PRINT N'PASS: P9 rejection leaves paid ticket unchanged';
EXEC dbo.sp_RequestRefund 151,@Ticket,N'Stage6 second request',@Refund OUTPUT;
EXEC dbo.sp_ProcessRefund 1,@Refund,N'Approve';
BEGIN TRY
    EXEC dbo.sp_ProcessRefund 1,@Refund,N'Approve';
    THROW 51801, N'P9 repeat approval: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50083 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
IF NOT EXISTS(SELECT 1 FROM dbo.REFUND WHERE RefundID=@Refund AND RefundStatus=N'Completed') OR NOT EXISTS(SELECT 1 FROM dbo.TICKET WHERE TicketID=@Ticket AND TicketStatus=N'Refunded') OR NOT EXISTS(SELECT 1 FROM dbo.PAYMENT WHERE PaymentID=@Payment AND PaymentStatus=N'Refunded') OR NOT EXISTS(SELECT 1 FROM dbo.COMMISSION WHERE TicketID=@Ticket AND CommissionStatus=N'Cancelled') OR NOT EXISTS(SELECT 1 FROM dbo.SESSION_SEAT WHERE SessionSeatID=@Seat AND AvailabilityStatus=N'Available') THROW 51803, N'P9 approval completes refund, cancels commission and releases seat failed', 1;
PRINT N'PASS: P9 approval completes refund, cancels commission and releases seat';
SELECT @Seat2=MIN(SessionSeatID) FROM dbo.fn_AvailableSessionSeats(@OtherSession,SYSDATETIME());
SET @Json=CONCAT(N'[',@Seat2,N']');
EXEC dbo.sp_CreateReservation 152,@Json,@ExpiredReservation OUTPUT,@TempAmount OUTPUT;
BEGIN TRY
    EXEC dbo.sp_CompletePayment 152,@ExpiredReservation,@TempAmount,N'CreditCard',N'S6-OK',@Bad OUTPUT;
    THROW 51801, 'Duplicate transaction reference accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN(2601,2627) THROW;
END CATCH;
IF @@TRANCOUNT<>0 OR EXISTS(SELECT 1 FROM dbo.PAYMENT WHERE ReservationID=@ExpiredReservation)
   OR NOT EXISTS(SELECT 1 FROM dbo.RESERVATION WHERE ReservationID=@ExpiredReservation AND ReservationStatus=N'Pending')
   OR NOT EXISTS(SELECT 1 FROM dbo.SESSION_SEAT WHERE SessionSeatID=@Seat2 AND AvailabilityStatus=N'Reserved')
    THROW 51803, 'Duplicate transaction reference rollback failed', 1;
PRINT N'PASS: P6 duplicate transaction reference triggers rollback and preserves reservation';

UPDATE dbo.RESERVATION SET ReservationDateTime=DATEADD(minute,-20,SYSDATETIME()),ExpirationDateTime=DATEADD(minute,-1,SYSDATETIME()) WHERE ReservationID=@ExpiredReservation;
BEGIN TRY
    EXEC dbo.sp_CompletePayment 152,@ExpiredReservation,@TempAmount,N'DebitCard',N'S6-EXPIRED',@Bad OUTPUT;
    THROW 51801, N'P6 expired hold: unexpectedly accepted', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50054 THROW;
END CATCH;
IF @@TRANCOUNT <> 0 THROW 51802, 'Transaction left open', 1;
IF NOT EXISTS(SELECT 1 FROM dbo.RESERVATION WHERE ReservationID=@ExpiredReservation AND ReservationStatus=N'Pending') OR EXISTS(SELECT 1 FROM dbo.PAYMENT WHERE ReservationID=@ExpiredReservation) THROW 51803, N'Expired payment rejected without payment row failed', 1;
PRINT N'PASS: Expired payment rejected without payment row';
EXEC dbo.sp_ExpireReservations @Count OUTPUT;
IF @Count<1 OR NOT EXISTS(SELECT 1 FROM dbo.RESERVATION WHERE ReservationID=@ExpiredReservation AND ReservationStatus=N'Expired') OR NOT EXISTS(SELECT 1 FROM dbo.TICKET WHERE ReservationID=@ExpiredReservation AND TicketStatus=N'Cancelled') OR NOT EXISTS(SELECT 1 FROM dbo.SESSION_SEAT WHERE SessionSeatID=@Seat2 AND AvailabilityStatus=N'Available') THROW 51803, N'P7 expired reservation and released seat failed', 1;
PRINT N'PASS: P7 expired reservation and released seat';
IF @@TRANCOUNT<>0 THROW 51803, N'No open transaction failed', 1;
PRINT N'PASS: No open transaction';
SELECT @Event AS FixtureEventID,@Session AS SessionID,@Reservation AS PaidReservationID,@Refund AS CompletedRefundID,@ExpiredReservation AS ExpiredReservationID;
CREATE TABLE #DemoLogin (UserID int, FirstName nvarchar(50), LastName nvarchar(50), UserRole nvarchar(20), PasswordHash nvarchar(255));
INSERT #DemoLogin EXEC dbo.sp_GetLoginUser N'admin.001@example.com';
INSERT #DemoLogin EXEC dbo.sp_GetLoginUser N'organizer.106@example.com';
INSERT #DemoLogin EXEC dbo.sp_GetLoginUser N'venuemanager.051@example.com';
INSERT #DemoLogin EXEC dbo.sp_GetLoginUser N'customer.151@example.com';
INSERT #DemoLogin EXEC dbo.sp_GetLoginUser N'no-such-stage6-account@example.com';
IF (SELECT COUNT(*) FROM #DemoLogin)<>4
   OR NOT EXISTS(SELECT 1 FROM #DemoLogin WHERE UserID=1 AND UserRole=N'Admin')
   OR NOT EXISTS(SELECT 1 FROM #DemoLogin WHERE UserID=106 AND UserRole=N'Organizer')
   OR NOT EXISTS(SELECT 1 FROM #DemoLogin WHERE UserID=51 AND UserRole=N'VenueManager')
   OR NOT EXISTS(SELECT 1 FROM #DemoLogin WHERE UserID=151 AND UserRole=N'Customer')
   OR EXISTS(SELECT 1 FROM #DemoLogin WHERE PasswordHash NOT LIKE N'pbkdf2_sha256$%')
   THROW 51803, 'Demo account role or hash format failed', 1;
PRINT N'PASS: P13 returns four active demo accounts with their expected roles; unknown email excluded';
