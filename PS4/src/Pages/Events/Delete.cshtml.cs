using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Events;

public class DeleteModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }

    public string? Name { get; private set; }
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        Name = (await db.QueryAsync(
            "SELECT EventName FROM dbo.vw_EventList WHERE EventID = @ID AND (@OwnerID IS NULL OR OrganizerID = @OwnerID)",
            r => r.Get<string>("EventName"),
            Db.Int("@ID", Id), Db.Int("@OwnerID", User.OwnerFilter()))).FirstOrDefault();
        return Name is null ? NotFound() : Page();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        try
        {
            await db.ExecuteAsync("dbo.sp_DeleteEvent",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@EventID", Id));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return await OnGetAsync();
        }

        TempData["Success"] = "The event was deleted.";
        return RedirectToPage("Index");
    }
}
