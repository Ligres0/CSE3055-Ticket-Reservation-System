using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Events;

public class EditModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }
    [BindProperty] public EventInput Input { get; set; } = new();
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        var found = (await db.QueryAsync("""
            SELECT EventName, GenreID, EventDescription, Duration, BasePrice
            FROM dbo.vw_EventList
            WHERE EventID = @ID AND (@OwnerID IS NULL OR OrganizerID = @OwnerID)
            """,
            r => new EventInput
            {
                Name = r.Get<string>("EventName")!,
                GenreId = r.Get<int>("GenreID"),
                Description = r.Get<string>("EventDescription")!,
                Duration = r.Get<int>("Duration"),
                BasePrice = r.Get<decimal>("BasePrice")
            },
            Db.Int("@ID", Id), Db.Int("@OwnerID", User.OwnerFilter()))).FirstOrDefault();
        if (found is null)
            return NotFound();

        Input = found;
        return await FormAsync();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        if (!ModelState.IsValid)
            return await FormAsync();

        try
        {
            await db.ExecuteAsync("dbo.sp_UpdateEvent",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@EventID", Id),
                Db.Int("@GenreID", Input.GenreId),
                Db.Text("@EventName", 150, Input.Name),
                Db.Text("@EventDescription", 1000, Input.Description),
                Db.Int("@Duration", Input.Duration),
                Db.Money("@BasePrice", Input.BasePrice));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return await FormAsync();
        }

        TempData["Success"] = "The event was updated.";
        return RedirectToPage("Index");
    }

    private async Task<IActionResult> FormAsync()
    {
        ViewData["Genres"] = await EventInput.GenresAsync(db);
        return Page();
    }
}
