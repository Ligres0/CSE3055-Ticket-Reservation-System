/* 07_triggers.sql - T1-T5. All triggers are set-based (work for multi-row statements). */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- T1: audit. Writes old and new values of changed or deleted payments to AuditLog.
CREATE OR ALTER TRIGGER dbo.trg_Payment_Audit
ON dbo.PAYMENT
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.AuditLog (TableName, RecordKey, OperationType, OldValues, NewValues, ChangedBy)
    SELECT N'PAYMENT',
           CONVERT(NVARCHAR(200), d.PaymentID),
           CASE WHEN i.PaymentID IS NULL THEN N'DELETE' ELSE N'UPDATE' END,
           (SELECT d.PaymentAmount, d.PaymentMethod, d.PaymentStatus,
                   d.TransactionReference, d.PaymentDateTime
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
           CASE WHEN i.PaymentID IS NOT NULL THEN
               (SELECT i.PaymentAmount, i.PaymentMethod, i.PaymentStatus,
                       i.TransactionReference, i.PaymentDateTime
                FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
           END,
           USER_NAME()
    FROM deleted d
    LEFT JOIN inserted i ON i.PaymentID = d.PaymentID;
END;
GO

-- T2: BR-13. Two sessions that are not cancelled cannot overlap in the same hall.
CREATE OR ALTER TRIGGER dbo.trg_EventSession_NoOverlap
ON dbo.EVENT_SESSION
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.EVENT_SESSION es
          ON es.HallID = i.HallID
         AND es.SessionID <> i.SessionID
         AND es.StartDateTime < i.EndDateTime
         AND es.EndDateTime > i.StartDateTime
        WHERE i.SessionStatus <> N'Cancelled'
          AND es.SessionStatus <> N'Cancelled'
    )
        THROW 50201, N'BR-13: Sessions in the same hall cannot overlap.', 1;
END;
GO

-- T3: BR-22. A session seat must belong to the hall of its session.
CREATE OR ALTER TRIGGER dbo.trg_SessionSeat_SameHall
ON dbo.SESSION_SEAT
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.EVENT_SESSION es ON es.SessionID = i.SessionID
        JOIN dbo.SEAT s ON s.SeatID = i.SeatID
        WHERE s.HallID <> es.HallID
    )
        THROW 50202, N'BR-22: The seat does not belong to the hall of this session.', 1;
END;
GO

-- T4: derived value. RESERVATION.TotalAmount = sum of the prices of its tickets.
CREATE OR ALTER TRIGGER dbo.trg_Ticket_ReservationTotal
ON dbo.TICKET
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE r
    SET TotalAmount = COALESCE(
            (SELECT SUM(t.TicketPrice)
             FROM dbo.TICKET t
             WHERE t.ReservationID = r.ReservationID), 0)
    FROM dbo.RESERVATION r
    WHERE r.ReservationID IN (SELECT ReservationID FROM inserted
                              UNION
                              SELECT ReservationID FROM deleted);
END;
GO

-- T5: soft delete. DELETE on a session cancels it instead of removing the row.
CREATE OR ALTER TRIGGER dbo.trg_EventSession_SoftDelete
ON dbo.EVENT_SESSION
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM deleted d
        JOIN dbo.SESSION_SEAT ss ON ss.SessionID = d.SessionID
        JOIN dbo.TICKET t ON t.SessionSeatID = ss.SessionSeatID
        WHERE t.TicketStatus IN (N'Reserved', N'Issued', N'Used')
    )
        THROW 50203, N'A session with active tickets cannot be deleted.', 1;

    UPDATE es
    SET SessionStatus = N'Cancelled'
    FROM dbo.EVENT_SESSION es
    JOIN deleted d ON d.SessionID = es.SessionID
    WHERE es.SessionStatus = N'Scheduled';
END;
GO
