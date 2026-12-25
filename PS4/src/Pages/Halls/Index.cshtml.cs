using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Halls;

public class IndexModel(Db db) : PageModel
{
    public record Row(int Id, string Venue, string Name, string Type, int Floor, int Capacity, string Status);

    public List<Row> Rows { get; private set; } = [];

    public int? VenueId { get; private set; }
    public string? VenueName { get; private set; }

    public async Task<IActionResult> OnGetAsync(int? venueId)
    {
        if (!ModelState.IsValid)
            return BadRequest();

        VenueId = venueId;
        if (venueId.HasValue)
        {
            VenueName = (await db.QueryAsync("""
                SELECT VenueName FROM dbo.vw_VenueList
                WHERE VenueID = @VenueID AND (@OwnerID IS NULL OR VenueManagerID = @OwnerID)
                """, r => r.Get<string>("VenueName"), Db.Int("@VenueID", venueId),
                Db.Int("@OwnerID", User.OwnerFilter()))).FirstOrDefault();

            if (VenueName is null)
                return NotFound();
        }
        Rows = await db.QueryAsync("""
            SELECT HallID, VenueName, HallName, HallType, FloorNumber, Capacity, HallStatus
            FROM dbo.vw_HallList
            WHERE (@OwnerID IS NULL OR VenueManagerID = @OwnerID)
              AND (@VenueID IS NULL OR VenueID = @VenueID)
            ORDER BY VenueName, HallName
            """,
            r => new Row(
                r.Get<int>("HallID"), r.Get<string>("VenueName")!, r.Get<string>("HallName")!,
                r.Get<string>("HallType")!, r.Get<int>("FloorNumber"), r.Get<int>("Capacity"),
                r.Get<string>("HallStatus")!),
            Db.Int("@OwnerID", User.OwnerFilter()), Db.Int("@VenueID", venueId));
        return Page();
    }
}
