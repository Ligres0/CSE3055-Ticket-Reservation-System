IF DB_NAME() <> N'Stage6_150123003' THROW 51800, 'Use isolated database only.', 1;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NUMERIC_ROUNDABORT OFF;
GO
IF DB_NAME() <> N'Stage6_150123003' THROW 51800, 'Use isolated database only.', 1;
DECLARE @OrganizerID INT=106, @EventID INT, @First INT, @Second INT, @PackageID INT, @ReservationID INT, @PaymentID INT,
        @Total DECIMAL(12,2), @Expected DECIMAL(12,2), @SeatA INT, @SeatB INT, @BadID INT, @BadTotal DECIMAL(12,2),
        @Now DATETIME2(0)=SYSDATETIME(), @Open DATETIME2(0), @Close DATETIME2(0), @PackageOpen DATETIME2(0), @PackageClose DATETIME2(0), @A DATETIME2(0), @B DATETIME2(0), @Sessions NVARCHAR(MAX), @Seats NVARCHAR(MAX);
SET @Open=DATEADD(HOUR,-2,@Now); SET @Close=DATEADD(DAY,40,@Now); SET @PackageOpen=DATEADD(HOUR,-1,@Now); SET @PackageClose=DATEADD(DAY,30,@Now);
SET @A=DATEADD(DAY,180,@Now); SET @B=DATEADD(DAY,182,@Now);
EXEC dbo.sp_CreateEvent @OrganizerID,1,N'Stage 5 test event',N'Isolated test only',90,200,@EventID OUTPUT;
EXEC dbo.sp_CreateEventSession @OrganizerID,@EventID,1,@A,@Open,@Close,@First OUTPUT,NULL;
EXEC dbo.sp_CreateEventSession @OrganizerID,@EventID,1,@B,@Open,@Close,@Second OUTPUT,NULL;
-- Exact P12 used by new helper
CREATE TABLE #Search (SessionID INT, EventID INT, EventName NVARCHAR(150), EventType NVARCHAR(10), GenreName NVARCHAR(100), City NVARCHAR(100), VenueName NVARCHAR(150), HallName NVARCHAR(100), StartDateTime DATETIME2(0), EndDateTime DATETIME2(0), LowestPrice DECIMAL(12,2), TotalMatches BIGINT);
DECLARE @PageNumber INT=1,@PageSize INT=100;
INSERT INTO #Search EXEC dbo.sp_SearchEventSessions @PageNumber=@PageNumber,@PageSize=@PageSize;
IF (SELECT COUNT(*) FROM #Search s JOIN dbo.vw_EventList e ON e.EventID=s.EventID WHERE e.OrganizerID=@OrganizerID AND s.SessionID IN(@First,@Second))<>2 THROW 51601,'P12/V9 own sessions not found in test',1;
PRINT 'PASS: P4 outputs and P12/V9 ownership-based session selection';
-- F3 function and scope: all returned events must be of this organizer
EXECUTE AS USER='demo_organizer';
IF EXISTS(SELECT 1 FROM dbo.fn_OrganizerRevenue(@OrganizerID) f LEFT JOIN dbo.vw_EventList e ON e.EventID=f.EventID WHERE e.OrganizerID<>@OrganizerID OR e.EventID IS NULL OR f.NetRevenue<>f.GrossRevenue-f.RefundTotal-f.CommissionTotal) THROW 51602,'F3 scope or revenue calculation mismatch',1;
REVERT;
PRINT 'PASS: F3 organizer revenue scope and net amount';
-- P10 with malformed session membership and invalid discount
SET @Sessions=CONCAT('[',@First,',',@First,']');
BEGIN TRY
 EXEC dbo.sp_CreateTicketPackage @OrganizerID,N'Stage5 bad package',N'Test',10,@PackageOpen,@PackageClose,@Sessions,@BadID OUTPUT;
 THROW 51603,'P10 duplicate session accepted',1;
END TRY BEGIN CATCH IF ERROR_NUMBER()<>50093 THROW; END CATCH;
SET @Sessions=CONCAT('[',@First,',',@Second,']');
BEGIN TRY
 EXEC dbo.sp_CreateTicketPackage @OrganizerID,N'Stage5 bad rate',N'Test',100,@PackageOpen,@PackageClose,@Sessions,@BadID OUTPUT;
 THROW 51604,'P10 invalid rate accepted',1;
END TRY BEGIN CATCH IF ERROR_NUMBER()<>50092 THROW; END CATCH;
EXEC dbo.sp_CreateTicketPackage @OrganizerID,N'Stage5 valid package',N'Test two sessions',12.50,@PackageOpen,@PackageClose,@Sessions,@PackageID OUTPUT;
IF @PackageID IS NULL OR (SELECT COUNT(*) FROM dbo.PACKAGE_EVENT WHERE PackageID=@PackageID AND SessionID IN(@First,@Second))<>2 OR NOT EXISTS(SELECT 1 FROM dbo.TICKET_PACKAGE WHERE PackageID=@PackageID AND OrganizerID=@OrganizerID AND DiscountRate=12.50 AND PackageStatus=N'Active') THROW 51605,'P10 incorrect package',1;
PRINT CONCAT('PASS: P10 package ',@PackageID,' with two real sessions and 12.50% discount; invalid cases rejected');
-- F2 seat options and amount calculation
SELECT TOP(1) @SeatA=SessionSeatID,@Expected=ROUND(CurrentPrice*0.875,2) FROM dbo.fn_AvailableSessionSeats(@First,SYSDATETIME()) ORDER BY SeatNo;
SELECT TOP(1) @SeatB=SessionSeatID,@Expected=@Expected+ROUND(CurrentPrice*0.875,2) FROM dbo.fn_AvailableSessionSeats(@Second,SYSDATETIME()) ORDER BY SeatNo;
IF @SeatA IS NULL OR @SeatB IS NULL THROW 51606,'F2 no seats',1;
SET @Seats=CONCAT('[',@SeatA,',',@SeatB,']');
BEGIN TRY
 EXEC dbo.sp_CreateReservation 151,@Seats,@BadID OUTPUT,@BadTotal OUTPUT,-1;
 THROW 51607,'P5 invalid package accepted',1;
END TRY BEGIN CATCH IF ERROR_NUMBER()<>50046 THROW; END CATCH;
IF EXISTS(SELECT 1 FROM dbo.SESSION_SEAT WHERE SessionSeatID IN(@SeatA,@SeatB) AND AvailabilityStatus<>N'Available') THROW 51608,'P5 wrong package left reserved seats',1;
EXEC dbo.sp_CreateReservation 151,@Seats,@ReservationID OUTPUT,@Total OUTPUT,@PackageID;
IF @Total<>@Expected OR (SELECT COUNT(*) FROM dbo.TICKET WHERE ReservationID=@ReservationID AND PackageID=@PackageID AND TicketStatus=N'Reserved')<>2 THROW 51609,'P5 package total or tickets mismatch',1;
PRINT CONCAT('PASS: F2/P5 one seat per session, incorrect package rejected, discounted total ',@Total);
IF (SELECT COUNT(*) FROM dbo.fn_CustomerTickets(151) WHERE ReservationID=@ReservationID AND TotalAmount=@Expected AND ReservationStatus=N'Pending')<>2 OR EXISTS(SELECT 1 FROM dbo.fn_CustomerTickets(152) WHERE ReservationID=@ReservationID) THROW 51610,'F4 reservation ownership or total mismatch',1;
BEGIN TRY
 EXEC dbo.sp_CompletePayment 152,@ReservationID,@Total,N'CreditCard',N'STAGE5-REJECT',@BadID OUTPUT;
 THROW 51611,'P6 accepted different customer',1;
END TRY BEGIN CATCH IF ERROR_NUMBER()<>50051 THROW; END CATCH;
EXEC dbo.sp_CompletePayment 151,@ReservationID,@Total,N'CreditCard',N'STAGE5-TEST-PAYMENT',@PaymentID OUTPUT;
IF @PaymentID IS NULL OR (SELECT COUNT(*) FROM dbo.fn_CustomerTickets(151) WHERE ReservationID=@ReservationID AND TicketStatus=N'Issued' AND ReservationStatus=N'Confirmed')<>2 OR (SELECT COUNT(*) FROM dbo.SESSION_SEAT WHERE SessionSeatID IN(@SeatA,@SeatB) AND AvailabilityStatus=N'Sold')<>2 THROW 51612,'P6 package payment did not issue both tickets',1;
IF NOT EXISTS(SELECT 1 FROM dbo.fn_OrganizerRevenue(@OrganizerID) WHERE EventID=@EventID AND TicketsSold=2 AND GrossRevenue=@Expected AND NetRevenue=GrossRevenue-RefundTotal-CommissionTotal) THROW 51613,'F3 did not reflect package payment',1;
PRINT CONCAT('PASS: F4/P6 ownership, full package payment, two issued tickets, revenue updated; payment ',@PaymentID);
GO
IF DB_NAME() <> N'Stage6_150123003' THROW 51800, 'Use isolated database only.', 1;
-- Customer creation and rollback, with valid-format randomized salted hash supplied below
DECLARE @User INT,@BadID INT,@Hash NVARCHAR(255)=N'pbkdf2_sha256$600000$IyjkLmYMq1Aj1fpQ0+Km3Q==$ympT9EPgY69w06QP2QeoWeMkuy+VCn+CPKh7C1jEKho=';
EXEC dbo.sp_RegisterCustomer N'Stage',N'Five',N'stage5.success@example.com',@Hash,'2000-01-01',N'Test Street',N'Test District',N'Istanbul',N'34000',N'Both',N'+905550000000',@User OUTPUT,151;
IF NOT EXISTS(SELECT 1 FROM dbo.APP_USER u JOIN dbo.CUSTOMER c ON c.UserID=u.UserID JOIN dbo.USER_PHONE p ON p.UserID=u.UserID WHERE u.UserID=@User AND u.PasswordHash=@Hash AND u.UserRole=N'Customer' AND c.ReferrerCustomerID=151) THROW 51614,'P1 registration mismatch',1;
BEGIN TRY
 EXEC dbo.sp_RegisterCustomer N'Stage',N'Five',N'stage5.success@example.com',@Hash,'2000-01-01',N'Test Street',N'Test District',N'Istanbul',N'34000',N'Both',N'+905550000000',@BadID OUTPUT,NULL;
 THROW 51615,'Duplicate email accepted',1;
END TRY BEGIN CATCH IF ERROR_NUMBER()<>50005 THROW; END CATCH;
BEGIN TRY
 EXEC dbo.sp_RegisterCustomer N'Stage',N'Five',N'stage5.rollback@example.com',@Hash,'2000-01-01',N'Test Street',N'Test District',N'Istanbul',N'34000',N'Both',N'+905550000000',@BadID OUTPUT,-1;
 THROW 51616,'Invalid referrer accepted',1;
END TRY BEGIN CATCH IF ERROR_NUMBER()<>50006 THROW; END CATCH;
IF EXISTS(SELECT 1 FROM dbo.APP_USER WHERE Email=N'stage5.rollback@example.com') THROW 51617,'P1 partial write survived',1;
CREATE TABLE #Login(UserID INT,FirstName NVARCHAR(50),LastName NVARCHAR(50),UserRole NVARCHAR(20),PasswordHash NVARCHAR(255));
INSERT INTO #Login EXEC dbo.sp_GetLoginUser N'stage5.success@example.com';
IF NOT EXISTS(SELECT 1 FROM #Login WHERE UserID=@User AND UserRole=N'Customer' AND PasswordHash=@Hash) THROW 51618,'Login procedure does not return new account',1;
PRINT 'PASS: P1 registration with hashed password, P13 login lookup, duplicate rejection, invalid referrer rollback';
GO
IF DB_NAME() <> N'Stage6_150123003' THROW 51800, 'Use isolated database only.', 1;
DECLARE @OwnerID INT=51,@VenueID INT,@Other INT;
SELECT @VenueID=MIN(VenueID) FROM dbo.vw_VenueList WHERE VenueManagerID=@OwnerID;
SELECT @Other=MIN(VenueID) FROM dbo.vw_VenueList WHERE VenueManagerID<>@OwnerID;
EXECUTE AS USER='demo_venue_manager';
IF NOT EXISTS(SELECT 1 FROM dbo.vw_VenueList WHERE VenueID=@VenueID AND (@OwnerID IS NULL OR VenueManagerID=@OwnerID))
 OR EXISTS(SELECT 1 FROM dbo.vw_VenueList WHERE VenueID=@Other AND (@OwnerID IS NULL OR VenueManagerID=@OwnerID))
 THROW 51619,'V10 ownership mismatch',1;
IF EXISTS(SELECT 1 FROM dbo.vw_HallList WHERE (@OwnerID IS NULL OR VenueManagerID=@OwnerID) AND (@Other IS NULL OR VenueID=@Other)) THROW 51620,'V11 foreign halls returned',1;
SELECT HallID, VenueName, HallName, HallType, FloorNumber, Capacity, HallStatus FROM dbo.vw_HallList WHERE (@OwnerID IS NULL OR VenueManagerID=@OwnerID) AND (@VenueID IS NULL OR VenueID=@VenueID) ORDER BY VenueName, HallName;
REVERT;
PRINT 'PASS: V10/V11 owned venue and filtered hall lookup, other venue excluded';
GO
