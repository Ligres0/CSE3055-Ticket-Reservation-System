using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Venues;

public class EditModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }
    [BindProperty] public VenueInput Input { get; set; } = new();
    [BindProperty] public string Status { get; set; } = "";
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        var found = (await db.QueryAsync("""
            SELECT VenueName, Street, District, City, PostalCode, ContactPhone, VenueStatus
            FROM dbo.vw_VenueList
            WHERE VenueID = @ID AND (@OwnerID IS NULL OR VenueManagerID = @OwnerID)
            """,
            r => (Venue: new VenueInput
            {
                Name = r.Get<string>("VenueName")!,
                Street = r.Get<string>("Street")!,
                District = r.Get<string>("District")!,
                City = r.Get<string>("City")!,
                PostalCode = r.Get<string>("PostalCode")!,
                Phone = r.Get<string>("ContactPhone")!
            }, Status: r.Get<string>("VenueStatus")!),
            Db.Int("@ID", Id), Db.Int("@OwnerID", User.OwnerFilter()))).FirstOrDefault();
        if (found.Venue is null)
            return NotFound();

        (Input, Status) = found;
        ModelState.Clear();
        return Page();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        if (!ModelState.IsValid)
            return Page();

        try
        {
            await db.ExecuteAsync("dbo.sp_UpdateVenue",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@VenueID", Id),
                Db.Text("@VenueName", 150, Input.Name),
                Db.Text("@Street", 200, Input.Street),
                Db.Text("@District", 100, Input.District),
                Db.Text("@City", 100, Input.City),
                Db.Text("@PostalCode", 10, Input.PostalCode),
                Db.Text("@ContactPhone", 20, Input.Phone),
                Db.Text("@VenueStatus", 20, Status));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return Page();
        }

        TempData["Success"] = "The venue was updated.";
        return RedirectToPage("Index");
    }
}
