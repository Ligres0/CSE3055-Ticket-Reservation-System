using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Venues;

public class IndexModel(Db db) : PageModel
{
    public record Row(int Id, string Name, string Address, string City, string Phone,
                      string Manager, int Halls, string Status);

    public List<Row> Rows { get; private set; } = [];

    public async Task OnGetAsync()
    {
        Rows = await db.QueryAsync("""
            SELECT VenueID, VenueName, Street, District, PostalCode, City, ContactPhone,
                   ManagerName, HallCount, VenueStatus
            FROM dbo.vw_VenueList
            WHERE @OwnerID IS NULL OR VenueManagerID = @OwnerID
            ORDER BY VenueName
            """,
            r => new Row(
                r.Get<int>("VenueID"), r.Get<string>("VenueName")!,
                $"{r.Get<string>("Street")}, {r.Get<string>("PostalCode")} {r.Get<string>("District")}",
                r.Get<string>("City")!, r.Get<string>("ContactPhone")!, r.Get<string>("ManagerName")!,
                r.Get<int>("HallCount"), r.Get<string>("VenueStatus")!),
            Db.Int("@OwnerID", User.OwnerFilter()));
    }
}
