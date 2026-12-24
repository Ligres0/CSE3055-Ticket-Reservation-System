-- R1: database roles that match the four user roles. Tables are never granted directly;
-- data is changed through procedures and read through views and table functions.
-- sp_GetLoginUser returns password hashes, so no user role may execute it.
CREATE ROLE role_admin;
CREATE ROLE role_organizer;
CREATE ROLE role_venue_manager;
CREATE ROLE role_customer;
GO

-- role_admin
GRANT EXECUTE ON dbo.sp_VerifyOrganizer TO role_admin;
GRANT EXECUTE ON dbo.sp_ExpireReservations TO role_admin;
GRANT EXECUTE ON dbo.sp_ProcessRefund TO role_admin;
GRANT EXECUTE ON dbo.sp_SettleCommissions TO role_admin;
GRANT EXECUTE ON dbo.sp_UpdateEvent TO role_admin;
GRANT EXECUTE ON dbo.sp_DeleteEvent TO role_admin;
GRANT EXECUTE ON dbo.sp_CreateVenue TO role_admin;
GRANT EXECUTE ON dbo.sp_UpdateVenue TO role_admin;
GRANT EXECUTE ON dbo.sp_DeleteVenue TO role_admin;
GRANT EXECUTE ON dbo.sp_CreateHall TO role_admin;
GRANT EXECUTE ON dbo.sp_UpdateHall TO role_admin;
GRANT EXECUTE ON dbo.sp_DeleteHall TO role_admin;
GRANT EXECUTE ON dbo.sp_CreateSeatCategory TO role_admin;
GRANT EXECUTE ON dbo.sp_UpdateSeatCategory TO role_admin;
GRANT EXECUTE ON dbo.sp_DeleteSeatCategory TO role_admin;
GRANT SELECT ON dbo.vw_EventSalesRanking TO role_admin;
GRANT SELECT ON dbo.vw_OrganizerSalesTimeline TO role_admin;
GRANT SELECT ON dbo.vw_CityEventSales TO role_admin;
GRANT SELECT ON dbo.vw_SessionSalesSummary TO role_admin;
GRANT SELECT ON dbo.vw_CompletePackageCustomers TO role_admin;
GRANT SELECT ON dbo.vw_CustomerSupport TO role_admin;
GRANT SELECT ON dbo.vw_CustomerReferralHierarchy TO role_admin;
GRANT SELECT ON dbo.vw_EventList TO role_admin;
GRANT SELECT ON dbo.vw_VenueList TO role_admin;
GRANT SELECT ON dbo.vw_HallList TO role_admin;
GRANT SELECT ON dbo.vw_SeatCategoryList TO role_admin;
GRANT SELECT ON dbo.vw_GenreList TO role_admin;
GRANT SELECT ON dbo.vw_AuditLog TO role_admin;
GRANT SELECT ON dbo.vw_PendingRefunds TO role_admin;
GRANT SELECT ON dbo.vw_PendingOrganizers TO role_admin;
GO

-- role_organizer
GRANT EXECUTE ON dbo.sp_CreateEvent TO role_organizer;
GRANT EXECUTE ON dbo.sp_CreateEventSession TO role_organizer;
GRANT EXECUTE ON dbo.sp_CreateTicketPackage TO role_organizer;
GRANT EXECUTE ON dbo.sp_UpdateEvent TO role_organizer;
GRANT EXECUTE ON dbo.sp_DeleteEvent TO role_organizer;
GRANT SELECT ON dbo.vw_EventList TO role_organizer;
GRANT SELECT ON dbo.vw_VenueList TO role_organizer;
GRANT SELECT ON dbo.vw_HallList TO role_organizer;
GRANT SELECT ON dbo.vw_SeatCategoryList TO role_organizer;
GRANT SELECT ON dbo.vw_GenreList TO role_organizer;
GRANT SELECT ON dbo.fn_OrganizerRevenue TO role_organizer;
GO

-- role_venue_manager
GRANT EXECUTE ON dbo.sp_CreateEventSession TO role_venue_manager;
GRANT EXECUTE ON dbo.sp_UpdateVenue TO role_venue_manager;
GRANT EXECUTE ON dbo.sp_CreateHall TO role_venue_manager;
GRANT EXECUTE ON dbo.sp_UpdateHall TO role_venue_manager;
GRANT EXECUTE ON dbo.sp_DeleteHall TO role_venue_manager;
GRANT SELECT ON dbo.vw_VenueList TO role_venue_manager;
GRANT SELECT ON dbo.vw_HallList TO role_venue_manager;
GRANT SELECT ON dbo.vw_SeatCategoryList TO role_venue_manager;
GO

-- role_customer
GRANT EXECUTE ON dbo.sp_RegisterCustomer TO role_customer;
GRANT EXECUTE ON dbo.sp_CreateReservation TO role_customer;
GRANT EXECUTE ON dbo.sp_CompletePayment TO role_customer;
GRANT EXECUTE ON dbo.sp_RequestRefund TO role_customer;
GRANT EXECUTE ON dbo.sp_SearchEventSessions TO role_customer;
GRANT SELECT ON dbo.vw_SessionSeatAvailability TO role_customer;
GRANT SELECT ON dbo.fn_AvailableSessionSeats TO role_customer;
GRANT SELECT ON dbo.fn_CustomerTickets TO role_customer;
GRANT SELECT ON dbo.vw_GenreList TO role_customer;
GO

-- DENY wins over any later GRANT: no direct data changes, no access to accounts or the audit table.
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO role_admin;
DENY SELECT ON dbo.APP_USER TO role_admin;
DENY SELECT ON dbo.AuditLog TO role_admin;
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO role_organizer;
DENY SELECT ON dbo.APP_USER TO role_organizer;
DENY SELECT ON dbo.AuditLog TO role_organizer;
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO role_venue_manager;
DENY SELECT ON dbo.APP_USER TO role_venue_manager;
DENY SELECT ON dbo.AuditLog TO role_venue_manager;
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO role_customer;
DENY SELECT ON dbo.APP_USER TO role_customer;
DENY SELECT ON dbo.AuditLog TO role_customer;
GO

-- REVOKE: the organizer was given the sales ranking, which shows other organizers' events, so it is taken back.
GRANT SELECT ON dbo.vw_EventSalesRanking TO role_organizer;
REVOKE SELECT ON dbo.vw_EventSalesRanking FROM role_organizer;
GO

CREATE USER demo_admin WITHOUT LOGIN;
ALTER ROLE role_admin ADD MEMBER demo_admin;
CREATE USER demo_organizer WITHOUT LOGIN;
ALTER ROLE role_organizer ADD MEMBER demo_organizer;
CREATE USER demo_venue_manager WITHOUT LOGIN;
ALTER ROLE role_venue_manager ADD MEMBER demo_venue_manager;
CREATE USER demo_customer WITHOUT LOGIN;
ALTER ROLE role_customer ADD MEMBER demo_customer;
GO
