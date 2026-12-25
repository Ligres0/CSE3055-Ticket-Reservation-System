using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Events;

public class IndexModel(Db db) : PageModel
{
    public record Row(int Id, string Name, string Organizer, string Type, string Genre, int Duration,
                      decimal BasePrice, int Sessions, string Status);

    public List<Row> Rows { get; private set; } = [];

    public async Task OnGetAsync()
    {
        Rows = await db.QueryAsync("""
            SELECT EventID, EventName, OrganizationName, EventType, GenreName, Duration, BasePrice,
                   SessionCount, EventStatus
            FROM dbo.vw_EventList
            WHERE @OwnerID IS NULL OR OrganizerID = @OwnerID
            ORDER BY EventName
            """,
            r => new Row(
                r.Get<int>("EventID"), r.Get<string>("EventName")!, r.Get<string>("OrganizationName")!,
                r.Get<string>("EventType")!, r.Get<string>("GenreName")!, r.Get<int>("Duration"),
                r.Get<decimal>("BasePrice"), r.Get<int>("SessionCount"), r.Get<string>("EventStatus")!),
            Db.Int("@OwnerID", User.OwnerFilter()));
    }
}
