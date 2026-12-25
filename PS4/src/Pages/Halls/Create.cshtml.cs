using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.AspNetCore.Mvc.Rendering;
using TicketApp.Data;

namespace TicketApp.Pages.Halls;

public class CreateModel(Db db) : PageModel
{
    [BindProperty] public HallInput Input { get; set; } = new();

    [BindProperty, Required, Display(Name = "Venue")]
    public int? VenueId { get; set; }

    public List<SelectListItem> Venues { get; private set; } = [];
    public string? Error { get; private set; }

    public async Task OnGetAsync(int? venueId)
    {
        await LoadAsync();
        if (venueId.HasValue && Venues.Any(v => v.Value == venueId.Value.ToString()))
            VenueId = venueId;
    }

    private async Task LoadAsync() =>
        Venues = await db.QueryAsync("""
            SELECT VenueID, VenueName, City
            FROM dbo.vw_VenueList
            WHERE @OwnerID IS NULL OR VenueManagerID = @OwnerID
            ORDER BY VenueName
            """,
            r => new SelectListItem($"{r.Get<string>("VenueName")}, {r.Get<string>("City")}", r.Get<int>("VenueID").ToString()),
            Db.Int("@OwnerID", User.OwnerFilter()));

    public async Task<IActionResult> OnPostAsync()
    {
        await LoadAsync();
        if (!ModelState.IsValid)
            return Page();

        try
        {
            await db.ExecuteAsync("dbo.sp_CreateHall",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@VenueID", VenueId),
                Db.Text("@HallName", 100, Input.Name),
                Db.Text("@HallType", 15, Input.Type),
                Db.Int("@FloorNumber", Input.Floor),
                Db.Output("@HallID"));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return Page();
        }

        TempData["Success"] = "The hall was created.";
        return RedirectToPage("Index");
    }
}
