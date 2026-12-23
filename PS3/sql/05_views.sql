GO

CREATE OR ALTER VIEW dbo.vw_EventSalesRanking
AS
SELECT e.EventID,
       e.EventName,
       g.EventType,
       COUNT(t.TicketID) AS SoldTicketCount,
       SUM(t.TicketPrice) AS GrossTicketValue,
       DENSE_RANK() OVER (
           PARTITION BY g.EventType
           ORDER BY COUNT(t.TicketID) DESC
       ) AS SalesRank
FROM dbo.[EVENT] e
JOIN dbo.[EVENT_GENRE] g ON g.GenreID = e.GenreID
JOIN dbo.[EVENT_SESSION] es ON es.EventID = e.EventID
JOIN dbo.[SESSION_SEAT] ss ON ss.SessionID = es.SessionID
JOIN dbo.[TICKET] t ON t.SessionSeatID = ss.SessionSeatID
WHERE t.TicketStatus IN (N'Issued', N'Used')
GROUP BY e.EventID, e.EventName, g.EventType;
GO

CREATE OR ALTER VIEW dbo.vw_OrganizerSalesTimeline
AS
SELECT o.UserID AS OrganizerID,
       o.OrganizationName,
       e.EventID,
       e.EventName,
       t.TicketID,
       t.IssueDateTime,
       t.TicketPrice,
       LAG(t.IssueDateTime) OVER (
           PARTITION BY o.UserID
           ORDER BY t.IssueDateTime, t.TicketID
       ) AS PreviousSaleDateTime,
       SUM(t.TicketPrice) OVER (
           PARTITION BY o.UserID
           ORDER BY t.IssueDateTime, t.TicketID
           ROWS UNBOUNDED PRECEDING
       ) AS RunningGrossSales
FROM dbo.[ORGANIZER] o
JOIN dbo.[EVENT] e ON e.OrganizerID = o.UserID
JOIN dbo.[EVENT_SESSION] es ON es.EventID = e.EventID
JOIN dbo.[SESSION_SEAT] ss ON ss.SessionID = es.SessionID
JOIN dbo.[TICKET] t ON t.SessionSeatID = ss.SessionSeatID
JOIN dbo.[PAYMENT] p ON p.ReservationID = t.ReservationID
WHERE t.IssueDateTime IS NOT NULL
  AND p.PaymentStatus IN
      (N'Completed', N'PartiallyRefunded', N'Refunded');
GO

CREATE OR ALTER VIEW dbo.vw_CityEventSales
AS
SELECT CASE WHEN GROUPING(v.City) = 1
            THEN N'All Cities' ELSE v.City END AS City,
       CASE WHEN GROUPING(g.EventType) = 1
            THEN N'All Types' ELSE g.EventType END AS EventType,
       COUNT(t.TicketID) AS SoldTicketCount,
       SUM(t.TicketPrice) AS GrossTicketValue
FROM dbo.[VENUE] v
JOIN dbo.[HALL] h ON h.VenueID = v.VenueID
JOIN dbo.[EVENT_SESSION] es ON es.HallID = h.HallID
JOIN dbo.[EVENT] e ON e.EventID = es.EventID
JOIN dbo.[EVENT_GENRE] g ON g.GenreID = e.GenreID
JOIN dbo.[SESSION_SEAT] ss ON ss.SessionID = es.SessionID
JOIN dbo.[TICKET] t ON t.SessionSeatID = ss.SessionSeatID
WHERE t.TicketStatus IN (N'Issued', N'Used')
GROUP BY ROLLUP (v.City, g.EventType)
HAVING COUNT(t.TicketID) >= 2;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

CREATE OR ALTER VIEW dbo.vw_SessionSalesSummary
WITH SCHEMABINDING
AS
SELECT ss.SessionID,
       COUNT_BIG(*) AS IssuedTicketCount,
       SUM(t.TicketPrice) AS GrossSales
FROM dbo.[SESSION_SEAT] ss
JOIN dbo.[TICKET] t ON t.SessionSeatID = ss.SessionSeatID
WHERE t.IssueDateTime IS NOT NULL
GROUP BY ss.SessionID;
GO

CREATE OR ALTER VIEW dbo.vw_CompletePackageCustomers
AS
SELECT c.UserID AS CustomerID,
       u.FirstName,
       u.LastName,
       tp.PackageID,
       tp.PackageName
FROM dbo.[CUSTOMER] c
JOIN dbo.[APP_USER] u ON u.UserID = c.UserID
CROSS JOIN dbo.[TICKET_PACKAGE] tp
WHERE EXISTS
(
    SELECT 1
    FROM dbo.[PACKAGE_EVENT] pe
    WHERE pe.PackageID = tp.PackageID
)
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.[PACKAGE_EVENT] pe
    WHERE pe.PackageID = tp.PackageID
      AND NOT EXISTS
      (
          SELECT 1
          FROM dbo.[RESERVATION] r
          JOIN dbo.[TICKET] t ON t.ReservationID = r.ReservationID
          JOIN dbo.[SESSION_SEAT] ss ON ss.SessionSeatID = t.SessionSeatID
          JOIN dbo.[PAYMENT] p ON p.ReservationID = r.ReservationID
          WHERE r.CustomerID = c.UserID
            AND t.PackageID = tp.PackageID
            AND ss.SessionID = pe.SessionID
            AND t.TicketStatus IN (N'Issued', N'Used')
            AND p.PaymentStatus IN (N'Completed', N'PartiallyRefunded')
      )
);
GO

CREATE OR ALTER VIEW dbo.vw_CustomerSupport
AS
SELECT c.UserID AS CustomerID,
       u.FirstName,
       u.LastName,
       LEFT(u.Email, 1) + N'***' AS MaskedEmail,
       u.AccountStatus,
       u.RegistrationDate,
       c.PreferredEventType
FROM dbo.[CUSTOMER] c
JOIN dbo.[APP_USER] u ON u.UserID = c.UserID;
GO

CREATE OR ALTER VIEW dbo.vw_CustomerReferralHierarchy
AS
WITH ReferralTree AS
(
    SELECT c.UserID AS CustomerID,
           c.ReferrerCustomerID,
           c.UserID AS RootCustomerID,
           0 AS ReferralLevel,
           CAST(N'/' + CONVERT(NVARCHAR(12), c.UserID) + N'/'
                AS NVARCHAR(MAX)) AS ReferralPath
    FROM dbo.[CUSTOMER] c
    WHERE c.ReferrerCustomerID IS NULL

    UNION ALL

    SELECT c.UserID,
           c.ReferrerCustomerID,
           rt.RootCustomerID,
           rt.ReferralLevel + 1,
           CAST(rt.ReferralPath + CONVERT(NVARCHAR(12), c.UserID) + N'/'
                AS NVARCHAR(MAX))
    FROM dbo.[CUSTOMER] c
    JOIN ReferralTree rt ON rt.CustomerID = c.ReferrerCustomerID
    WHERE CHARINDEX(N'/' + CONVERT(NVARCHAR(12), c.UserID) + N'/',
                    rt.ReferralPath) = 0
)
SELECT rt.CustomerID,
       u.FirstName,
       u.LastName,
       rt.ReferrerCustomerID,
       rt.RootCustomerID,
       rt.ReferralLevel,
       rt.ReferralPath
FROM ReferralTree rt
JOIN dbo.[APP_USER] u ON u.UserID = rt.CustomerID;
GO

CREATE OR ALTER VIEW dbo.vw_SessionSeatAvailability
AS
SELECT es.SessionID,
       e.EventName,
       es.StartDateTime,
       COUNT(ss.SessionSeatID) AS AssignedSeats,
       SUM(CASE WHEN ss.AvailabilityStatus = N'Available'
                THEN 1 ELSE 0 END) AS AvailableSeats,
       SUM(CASE WHEN ss.AvailabilityStatus = N'Reserved'
                THEN 1 ELSE 0 END) AS ReservedSeats,
       SUM(CASE WHEN ss.AvailabilityStatus = N'Sold'
                THEN 1 ELSE 0 END) AS SoldSeats,
       SUM(CASE WHEN ss.AvailabilityStatus = N'Blocked'
                THEN 1 ELSE 0 END) AS BlockedSeats
FROM dbo.[EVENT_SESSION] es
JOIN dbo.[EVENT] e ON e.EventID = es.EventID
LEFT JOIN dbo.[SESSION_SEAT] ss ON ss.SessionID = es.SessionID
GROUP BY es.SessionID, e.EventName, es.StartDateTime;
GO
