using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Categories;

public class DeleteModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }

    public string? Name { get; private set; }
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        Name = (await db.QueryAsync(
            "SELECT CategoryName FROM dbo.vw_SeatCategoryList WHERE CategoryID = @ID",
            r => r.Get<string>("CategoryName"),
            Db.Int("@ID", Id))).FirstOrDefault();
        return Name is null ? NotFound() : Page();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        try
        {
            await db.ExecuteAsync("dbo.sp_DeleteSeatCategory",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@CategoryID", Id));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return await OnGetAsync();
        }

        TempData["Success"] = "The seat category was deleted.";
        return RedirectToPage("Index");
    }
}
