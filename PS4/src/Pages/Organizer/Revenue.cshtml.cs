using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Organizer;

public class RevenueModel(Db db) : PageModel
{
    public record Row(int EventId, string EventName, int Tickets, decimal Gross,
                      decimal Refunds, decimal Commission, decimal Net);

    public List<Row> Rows { get; private set; } = [];

    public async Task OnGetAsync() =>
        Rows = await db.QueryAsync("""
            SELECT EventID, EventName, TicketsSold, GrossRevenue, RefundTotal, CommissionTotal, NetRevenue
            FROM dbo.fn_OrganizerRevenue(@OrganizerID)
            ORDER BY EventName, EventID
            """,
            r => new Row(r.Get<int>("EventID"), r.Get<string>("EventName")!, r.Get<int>("TicketsSold"),
                r.Get<decimal>("GrossRevenue"), r.Get<decimal>("RefundTotal"),
                r.Get<decimal>("CommissionTotal"), r.Get<decimal>("NetRevenue")),
            Db.Int("@OrganizerID", User.Id()));
}
