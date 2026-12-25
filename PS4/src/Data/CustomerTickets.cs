namespace TicketApp.Data;

public record CustomerTicket(
    int TicketId, int ReservationId, string ReservationStatus, DateTime Expires, decimal Total,
    string EventName, DateTime Starts, string Venue, string Hall, string Seat,
    decimal Price, string? Code, string Status)
{
    public bool IsPending => ReservationStatus == "Pending";
    public bool CanPay => IsPending && Expires > DateTime.Now;
    public bool CanRefund => Status == "Issued" && Starts > DateTime.Now;
}

public static class CustomerTickets
{
    // F4 returns only the tickets of the given customer.
    public static Task<List<CustomerTicket>> TicketsOfAsync(this Db db, int customerId) =>
        db.QueryAsync("SELECT * FROM dbo.fn_CustomerTickets(@CustomerID) ORDER BY StartDateTime DESC, TicketID",
            r => new CustomerTicket(
                r.Get<int>("TicketID"), r.Get<int>("ReservationID"), r.Get<string>("ReservationStatus")!,
                r.Get<DateTime>("ExpirationDateTime"), r.Get<decimal>("TotalAmount"),
                r.Get<string>("EventName")!, r.Get<DateTime>("StartDateTime"),
                r.Get<string>("VenueName")!, r.Get<string>("HallName")!, r.Get<string>("SeatLabel")!,
                r.Get<decimal>("TicketPrice"), r.Get<string>("TicketCode"), r.Get<string>("TicketStatus")!),
            Db.Int("@CustomerID", customerId));
}
