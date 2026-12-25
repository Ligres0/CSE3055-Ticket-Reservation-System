using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.AspNetCore.Mvc.Rendering;
using TicketApp.Data;

namespace TicketApp.Pages.Venues;

public class CreateModel(Db db) : PageModel
{
    [BindProperty] public VenueInput Input { get; set; } = new();

    [BindProperty, Required, Display(Name = "Venue manager")]
    public int? ManagerId { get; set; }

    public List<SelectListItem> Managers { get; private set; } = [];
    public string? Error { get; private set; }

    // Only managers who already have a venue are in the view.
    public async Task OnGetAsync() =>
        Managers = await db.QueryAsync(
            "SELECT DISTINCT VenueManagerID, ManagerName FROM dbo.vw_VenueList ORDER BY ManagerName",
            r => new SelectListItem(r.Get<string>("ManagerName"), r.Get<int>("VenueManagerID").ToString()));

    public async Task<IActionResult> OnPostAsync()
    {
        await OnGetAsync();
        if (!ModelState.IsValid)
            return Page();

        try
        {
            await db.ExecuteAsync("dbo.sp_CreateVenue",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@VenueManagerID", ManagerId),
                Db.Text("@VenueName", 150, Input.Name),
                Db.Text("@Street", 200, Input.Street),
                Db.Text("@District", 100, Input.District),
                Db.Text("@City", 100, Input.City),
                Db.Text("@PostalCode", 10, Input.PostalCode),
                Db.Text("@ContactPhone", 20, Input.Phone),
                Db.Output("@VenueID"));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return Page();
        }

        TempData["Success"] = "The venue was created.";
        return RedirectToPage("Index");
    }
}
