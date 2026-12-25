using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Venues;

public class DeleteModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }

    public string? Name { get; private set; }
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        Name = (await db.QueryAsync(
            "SELECT VenueName FROM dbo.vw_VenueList WHERE VenueID = @ID",
            r => r.Get<string>("VenueName"),
            Db.Int("@ID", Id))).FirstOrDefault();
        return Name is null ? NotFound() : Page();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        try
        {
            await db.ExecuteAsync("dbo.sp_DeleteVenue",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@VenueID", Id));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return await OnGetAsync();
        }

        TempData["Success"] = "The venue was deleted.";
        return RedirectToPage("Index");
    }
}
