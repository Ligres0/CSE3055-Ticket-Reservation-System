SET NOCOUNT ON;
IF DB_NAME() <> N'Stage6_150123003' THROW 51800, 'Use the isolated test database only.', 1;
DECLARE @Seat int;
SELECT @Seat=MIN(ss.SessionSeatID)
FROM dbo.SESSION_SEAT ss JOIN dbo.EVENT_SESSION es ON es.SessionID=ss.SessionID
JOIN dbo.[EVENT] e ON e.EventID=es.EventID
WHERE e.EventName=N'Stage6 integration fixture'
  AND es.SessionID=(SELECT MAX(SessionID) FROM dbo.EVENT_SESSION WHERE EventID=e.EventID);
IF @Seat IS NULL
   OR (SELECT COUNT(*) FROM dbo.TICKET WHERE SessionSeatID=@Seat AND TicketStatus IN (N'Reserved',N'Issued',N'Used'))<>1
   OR (SELECT COUNT(*) FROM dbo.TICKET t JOIN dbo.RESERVATION r ON r.ReservationID=t.ReservationID
       WHERE t.SessionSeatID=@Seat AND t.TicketStatus=N'Reserved' AND r.ReservationStatus=N'Pending' AND r.CustomerID IN (151,152))<>1
   OR NOT EXISTS(SELECT 1 FROM dbo.SESSION_SEAT WHERE SessionSeatID=@Seat AND AvailabilityStatus=N'Reserved')
   THROW 51803, 'Concurrent reservation check failed', 1;
PRINT N'PASS: concurrent reservation left exactly one active ticket and one pending hold';
