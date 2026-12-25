using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Halls;

public class EditModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }
    [BindProperty] public HallInput Input { get; set; } = new();
    [BindProperty] public string Status { get; set; } = "";
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        var found = (await db.QueryAsync("""
            SELECT HallName, HallType, FloorNumber, HallStatus
            FROM dbo.vw_HallList
            WHERE HallID = @ID AND (@OwnerID IS NULL OR VenueManagerID = @OwnerID)
            """,
            r => (Hall: new HallInput
            {
                Name = r.Get<string>("HallName")!,
                Type = r.Get<string>("HallType")!,
                Floor = r.Get<int>("FloorNumber")
            }, Status: r.Get<string>("HallStatus")!),
            Db.Int("@ID", Id), Db.Int("@OwnerID", User.OwnerFilter()))).FirstOrDefault();
        if (found.Hall is null)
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
            await db.ExecuteAsync("dbo.sp_UpdateHall",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@HallID", Id),
                Db.Text("@HallName", 100, Input.Name),
                Db.Text("@HallType", 15, Input.Type),
                Db.Int("@FloorNumber", Input.Floor),
                Db.Text("@HallStatus", 20, Status));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return Page();
        }

        TempData["Success"] = "The hall was updated.";
        return RedirectToPage("Index");
    }
}
