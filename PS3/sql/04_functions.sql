GO

CREATE OR ALTER FUNCTION dbo.fn_CalculateTicketPrice
(
    @SessionSeatID INT,
    @AsOf DATETIME2(0)
)
RETURNS DECIMAL(12,2)
AS
BEGIN
    DECLARE @SessionID INT,
            @SessionStart DATETIME2(0),
            @BasePrice DECIMAL(12,2),
            @CategoryMultiplier DECIMAL(8,4),
            @OccupancyRate DECIMAL(18,6),
            @RuleMultiplier DECIMAL(8,4) = 1;

    SELECT @SessionID = es.SessionID,
           @SessionStart = es.StartDateTime,
           @BasePrice = e.BasePrice,
           @CategoryMultiplier = sc.PriceMultiplier
    FROM dbo.[SESSION_SEAT] ss
    JOIN dbo.[EVENT_SESSION] es ON es.SessionID = ss.SessionID
    JOIN dbo.[EVENT] e ON e.EventID = es.EventID
    JOIN dbo.[SEAT] s ON s.SeatID = ss.SeatID
    JOIN dbo.[SEAT_CATEGORY] sc ON sc.CategoryID = s.CategoryID
    WHERE ss.SessionSeatID = @SessionSeatID;

    IF @SessionID IS NULL OR @AsOf IS NULL
        RETURN NULL;

    SELECT @OccupancyRate = COALESCE(
        100.0 * SUM(CASE WHEN ss.AvailabilityStatus = N'Sold'
                         THEN 1 ELSE 0 END)
        / NULLIF(COUNT(*), 0), 0)
    FROM dbo.[SESSION_SEAT] ss
    JOIN dbo.[SEAT] s ON s.SeatID = ss.SeatID
    WHERE ss.SessionID = @SessionID
      AND ss.AvailabilityStatus <> N'Blocked'
      AND s.SeatStatus = N'Active';

    SELECT TOP (1) @RuleMultiplier = pr.PriceMultiplier
    FROM dbo.[PRICING_RULE] pr
    WHERE pr.SessionID = @SessionID
      AND pr.RuleStatus = N'Active'
      AND @AsOf >= pr.StartDateTime
      AND @AsOf < pr.EndDateTime
      AND (
          (pr.RuleType = N'OccupancyBased'
           AND @OccupancyRate >= pr.ThresholdValue)
          OR
          (pr.RuleType = N'TimeBased'
           AND @AsOf <= @SessionStart
           AND DATEDIFF_BIG(SECOND, @AsOf, @SessionStart)
               <= pr.ThresholdValue * 3600)
      )
    ORDER BY pr.Priority ASC, pr.RuleID ASC;

    RETURN ROUND(@BasePrice * @CategoryMultiplier * @RuleMultiplier, 2);
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_AvailableSessionSeats
(
    @SessionID INT,
    @AsOf DATETIME2(0)
)
RETURNS TABLE
AS
RETURN
(
    SELECT ss.SessionSeatID,
           s.SeatLabel,
           s.RowNo,
           s.SeatNo,
           sc.CategoryTier,
           sc.CategoryName,
           s.IsAccessible,
           dbo.fn_CalculateTicketPrice(ss.SessionSeatID, @AsOf) AS CurrentPrice
    FROM dbo.[SESSION_SEAT] ss
    JOIN dbo.[SEAT] s ON s.SeatID = ss.SeatID
    JOIN dbo.[SEAT_CATEGORY] sc ON sc.CategoryID = s.CategoryID
    JOIN dbo.[EVENT_SESSION] es ON es.SessionID = ss.SessionID
    JOIN dbo.[EVENT] e ON e.EventID = es.EventID
    JOIN dbo.[SESSION_CATEGORY] sl
        ON sl.SessionID = ss.SessionID
       AND sl.CategoryID = s.CategoryID
    WHERE ss.SessionID = @SessionID
      AND ss.AvailabilityStatus = N'Available'
      AND s.SeatStatus = N'Active'
      AND s.HallID = es.HallID
      AND es.SessionStatus = N'Scheduled'
      AND e.EventStatus = N'Published'
      AND @AsOf >= es.SalesStartDateTime
      AND @AsOf < es.SalesEndDateTime
      AND sl.CategorySalesLimit > (
          SELECT COUNT(*)
          FROM dbo.[SESSION_SEAT] ss2
          JOIN dbo.[SEAT] s2 ON s2.SeatID = ss2.SeatID
          WHERE ss2.SessionID = ss.SessionID
            AND s2.CategoryID = s.CategoryID
            AND ss2.AvailabilityStatus IN (N'Reserved', N'Sold')
      )
);
GO

CREATE OR ALTER FUNCTION dbo.fn_OrganizerRevenue
(
    @OrganizerID INT
)
RETURNS @Revenue TABLE
(
    EventID INT NOT NULL,
    EventName NVARCHAR(150),
    TicketsSold INT,
    GrossRevenue DECIMAL(19,2),
    RefundTotal DECIMAL(19,2),
    CommissionTotal DECIMAL(19,2),
    NetRevenue DECIMAL(19,2)
)
AS
BEGIN
    ;WITH PaidTickets AS
    (
        SELECT es.EventID,
               t.TicketID,
               t.TicketPrice,
               COALESCE(r.RefundTotal, 0) AS RefundTotal,
               CASE
                   WHEN c.CommissionStatus IN (N'Pending', N'Settled')
                   THEN ROUND(
                       (t.TicketPrice - COALESCE(r.RefundTotal, 0))
                       * c.CommissionRate / 100.0, 2)
                   ELSE 0
               END AS CommissionAmount
        FROM dbo.[TICKET] t
        JOIN dbo.[SESSION_SEAT] ss ON ss.SessionSeatID = t.SessionSeatID
        JOIN dbo.[EVENT_SESSION] es ON es.SessionID = ss.SessionID
        JOIN dbo.[EVENT] e ON e.EventID = es.EventID
        JOIN dbo.[PAYMENT] p ON p.ReservationID = t.ReservationID
        LEFT JOIN dbo.[COMMISSION] c ON c.TicketID = t.TicketID
        OUTER APPLY
        (
            SELECT CAST(SUM(f.RefundAmount) AS DECIMAL(19,2)) AS RefundTotal
            FROM dbo.[REFUND] f
            WHERE f.TicketID = t.TicketID
              AND f.RefundStatus = N'Completed'
        ) r
        WHERE e.OrganizerID = @OrganizerID
          AND t.IssueDateTime IS NOT NULL
          AND p.PaymentStatus IN
              (N'Completed', N'PartiallyRefunded', N'Refunded')
    )
    INSERT INTO @Revenue
        (EventID, EventName, TicketsSold, GrossRevenue, RefundTotal,
         CommissionTotal, NetRevenue)
    SELECT e.EventID,
           e.EventName,
           COUNT(pt.TicketID),
           COALESCE(SUM(pt.TicketPrice), 0),
           COALESCE(SUM(pt.RefundTotal), 0),
           COALESCE(SUM(pt.CommissionAmount), 0),
           0
    FROM dbo.[EVENT] e
    LEFT JOIN PaidTickets pt ON pt.EventID = e.EventID
    WHERE e.OrganizerID = @OrganizerID
    GROUP BY e.EventID, e.EventName;

    UPDATE @Revenue
    SET NetRevenue = GrossRevenue - RefundTotal - CommissionTotal;

    RETURN;
END;
GO
