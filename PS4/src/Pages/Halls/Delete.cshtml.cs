using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Halls;

public class DeleteModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }

    public string? Name { get; private set; }
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        Name = (await db.QueryAsync(
            "SELECT HallName FROM dbo.vw_HallList WHERE HallID = @ID AND (@OwnerID IS NULL OR VenueManagerID = @OwnerID)",
            r => r.Get<string>("HallName"),
            Db.Int("@ID", Id), Db.Int("@OwnerID", User.OwnerFilter()))).FirstOrDefault();
        return Name is null ? NotFound() : Page();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        try
        {
            await db.ExecuteAsync("dbo.sp_DeleteHall",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@HallID", Id));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return await OnGetAsync();
        }

        TempData["Success"] = "The hall was deleted.";
        return RedirectToPage("Index");
    }
}
