SET NOCOUNT ON;
SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NUMERIC_ROUNDABORT OFF;
IF DB_NAME() <> N'Stage6_150123003' THROW 51800, 'Use the isolated test database only.', 1;
DECLARE @Seat int, @Reservation int, @Amount decimal(12,2), @Json nvarchar(max),
        @Started datetime2(3)=SYSDATETIME();
-- Read only the stable fixture ID without waiting for the winning hold.
SELECT @Seat=MIN(ss.SessionSeatID)
FROM dbo.SESSION_SEAT ss WITH (READUNCOMMITTED) JOIN dbo.EVENT_SESSION es ON es.SessionID=ss.SessionID
JOIN dbo.[EVENT] e ON e.EventID=es.EventID
WHERE e.EventName=N'Stage6 integration fixture'
  AND es.SessionID=(SELECT MAX(SessionID) FROM dbo.EVENT_SESSION WHERE EventID=e.EventID);
IF @Seat IS NULL THROW 51800, 'Run integration.sql first.', 1;
SET @Json=CONCAT(N'[',@Seat,N']');
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_CreateReservation $(Customer), @Json, @Reservation OUTPUT, @Amount OUTPUT;
    WAITFOR DELAY '00:00:04';
    COMMIT TRANSACTION;
    PRINT CONCAT('WIN customer=',$(Customer),' seat=',@Seat,' reservation=',@Reservation);
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER()<>50043 THROW;
    PRINT CONCAT('REJECT customer=',$(Customer),' seat=',@Seat,' error=',ERROR_NUMBER(),' elapsed_ms=',DATEDIFF(millisecond,@Started,SYSDATETIME()));
END CATCH;
IF @@TRANCOUNT<>0 THROW 51802, 'Transaction left open', 1;
