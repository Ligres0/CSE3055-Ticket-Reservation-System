using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Organizer;

public class EventsModel(Db db) : PageModel
{
    public record Row(int Id, string Name, string Type, string Genre, int Duration,
                      decimal BasePrice, int Sessions, string Status);

    public List<Row> Rows { get; private set; } = [];

    public async Task OnGetAsync()
    {
        Rows = await db.QueryAsync("""
            SELECT EventID, EventName, EventType, GenreName, Duration, BasePrice, SessionCount, EventStatus
            FROM dbo.vw_EventList
            WHERE OrganizerID = @OrganizerID
            ORDER BY EventName
            """,
            r => new Row(
                r.Get<int>("EventID"), r.Get<string>("EventName")!, r.Get<string>("EventType")!,
                r.Get<string>("GenreName")!, r.Get<int>("Duration"), r.Get<decimal>("BasePrice"),
                r.Get<int>("SessionCount"), r.Get<string>("EventStatus")!),
            Db.Int("@OrganizerID", User.Id()));
    }
}
