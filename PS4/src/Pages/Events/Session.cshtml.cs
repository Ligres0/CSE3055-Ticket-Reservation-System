using System.ComponentModel.DataAnnotations;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.AspNetCore.Mvc.Rendering;
using TicketApp.Data;

namespace TicketApp.Pages.Events;

public class SessionModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }

    [BindProperty, Required, Display(Name = "Hall")]
    public int? HallId { get; set; }

    [BindProperty, Required, Display(Name = "Session starts")]
    [Range(typeof(DateTime), "2000-01-01", "2100-01-01", ErrorMessage = "Choose a date before 2100.")]
    public DateTime? Starts { get; set; }

    [BindProperty, Required, Display(Name = "Sales start")]
    [Range(typeof(DateTime), "2000-01-01", "2100-01-01", ErrorMessage = "Choose a date before 2100.")]
    public DateTime? SalesStart { get; set; }

    [BindProperty, Required, Display(Name = "Sales end")]
    [Range(typeof(DateTime), "2000-01-01", "2100-01-01", ErrorMessage = "Choose a date before 2100.")]
    public DateTime? SalesEnd { get; set; }

    // Seat category ID -> the highest number of tickets to sell. Empty when the organizer did not set it.
    [BindProperty] public Dictionary<int, int?> Limits { get; set; } = [];

    public record Category(int Id, string Tier, string Name);

    public string? EventName { get; private set; }
    public int Duration { get; private set; }
    public int Sessions { get; private set; }
    public List<SelectListItem> Halls { get; private set; } = [];
    public List<Category> Categories { get; private set; } = [];
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        var found = (await db.QueryAsync("""
            SELECT EventName, Duration, SessionCount
            FROM dbo.vw_EventList
            WHERE EventID = @ID AND OrganizerID = @OrganizerID
            """,
            r => (Name: r.Get<string>("EventName"), Duration: r.Get<int>("Duration"), Sessions: r.Get<int>("SessionCount")),
            Db.Int("@ID", Id), Db.Int("@OrganizerID", User.Id()))).FirstOrDefault();
        if (found.Name is null)
            return NotFound();

        (EventName, Duration, Sessions) = found;
        Halls = await db.QueryAsync("""
            SELECT h.HallID, h.VenueName, h.HallName, h.HallType, h.Capacity, v.City
            FROM dbo.vw_HallList h
            JOIN dbo.vw_VenueList v ON v.VenueID = h.VenueID
            WHERE h.HallStatus = N'Active' AND v.VenueStatus = N'Active' AND h.Capacity > 0
            ORDER BY v.City, h.VenueName, h.HallName
            """,
            r => new SelectListItem(
                $"{r.Get<string>("City")}: {r.Get<string>("VenueName")}, {r.Get<string>("HallName")} ({r.Get<string>("HallType")}, {r.Get<int>("Capacity")} seats)",
                r.Get<int>("HallID").ToString()));
        Categories = await db.QueryAsync("""
            SELECT CategoryID, CategoryTier, CategoryName
            FROM dbo.vw_SeatCategoryList
            WHERE SeatCount > 0
            ORDER BY CategoryID
            """,
            r => new Category(r.Get<int>("CategoryID"), r.Get<string>("CategoryTier")!, r.Get<string>("CategoryName")!));
        return Page();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        if (!ModelState.IsValid)
            return await OnGetAsync();

        // Without any limit the procedure offers every seat of the hall.
        var limits = Limits
            .Where(limit => limit.Value is not null)
            .Select(limit => new { CategoryID = limit.Key, CategorySalesLimit = limit.Value })
            .ToList();
        var sessionId = Db.Output("@SessionID");
        try
        {
            await db.ExecuteAsync("dbo.sp_CreateEventSession",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@EventID", Id),
                Db.Int("@HallID", HallId),
                Db.Date("@StartDateTime", Starts),
                Db.Date("@SalesStartDateTime", SalesStart),
                Db.Date("@SalesEndDateTime", SalesEnd),
                Db.Text("@CategoryLimitsJson", -1, limits.Count == 0 ? null : JsonSerializer.Serialize(limits)),
                sessionId);
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return await OnGetAsync();
        }

        TempData["Success"] = $"Session {sessionId.Value} was created and the event is published.";
        return RedirectToPage("Index");
    }
}
