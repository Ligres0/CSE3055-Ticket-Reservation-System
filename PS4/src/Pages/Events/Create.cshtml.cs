using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Events;

public class CreateModel(Db db) : PageModel
{
    [BindProperty] public EventInput Input { get; set; } = new();
    public string? Error { get; private set; }

    public async Task OnGetAsync() => ViewData["Genres"] = await EventInput.GenresAsync(db);

    public async Task<IActionResult> OnPostAsync()
    {
        await OnGetAsync();
        if (!ModelState.IsValid)
            return Page();

        var eventId = Db.Output("@EventID");
        try
        {
            await db.ExecuteAsync("dbo.sp_CreateEvent",
                Db.Int("@OrganizerID", User.Id()),
                Db.Int("@GenreID", Input.GenreId),
                Db.Text("@EventName", 150, Input.Name),
                Db.Text("@EventDescription", 1000, Input.Description),
                Db.Int("@Duration", Input.Duration),
                Db.Money("@BasePrice", Input.BasePrice),
                eventId);
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return Page();
        }

        TempData["Success"] = "The event was created as a draft. Add a session to publish it.";
        return RedirectToPage("Session", new { id = (int)eventId.Value });
    }
}
