SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- V4: the unique clustered index that materializes the indexed view.
CREATE UNIQUE CLUSTERED INDEX UCIX_vw_SessionSalesSummary_SessionID
    ON dbo.vw_SessionSalesSummary (SessionID);
GO

-- I1 (composite): hall time-conflict check in sp_CreateEventSession and trigger T2.
CREATE NONCLUSTERED INDEX IX_EVENT_SESSION_HallID_StartDateTime
    ON dbo.EVENT_SESSION (HallID, StartDateTime)
    INCLUDE (EndDateTime, SessionStatus);
GO

-- I2 (covering): reservation history of one customer.
CREATE NONCLUSTERED INDEX IX_RESERVATION_CustomerID
    ON dbo.RESERVATION (CustomerID)
    INCLUDE (ReservationDateTime, ReservationStatus, TotalAmount);
GO

-- I3 (filtered): only pending reservations, searched by sp_ExpireReservations.
CREATE NONCLUSTERED INDEX IX_RESERVATION_Pending_Expiration
    ON dbo.RESERVATION (ExpirationDateTime)
    WHERE ReservationStatus = N'Pending';
GO

-- I4 (foreign key): tickets of a reservation (trigger T4, payment, expiry).
CREATE NONCLUSTERED INDEX IX_TICKET_ReservationID
    ON dbo.TICKET (ReservationID)
    INCLUDE (TicketStatus, TicketPrice);
GO

-- I5 (foreign key): events of one organizer (fn_OrganizerRevenue).
CREATE NONCLUSTERED INDEX IX_EVENT_OrganizerID
    ON dbo.[EVENT] (OrganizerID)
    INCLUDE (EventName);
GO
