using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Categories;

public class CreateModel(Db db) : PageModel
{
    [BindProperty] public CategoryInput Input { get; set; } = new();
    public string? Error { get; private set; }

    public async Task<IActionResult> OnPostAsync()
    {
        if (!ModelState.IsValid)
            return Page();

        try
        {
            await db.ExecuteAsync("dbo.sp_CreateSeatCategory",
                Db.Int("@ActorUserID", User.Id()),
                Db.Text("@CategoryTier", 10, Input.Tier),
                Db.Text("@CategoryName", 80, Input.Name),
                Db.Text("@CategoryDescription", 500, Input.Description),
                Db.Decimal("@PriceMultiplier", 8, 4, Input.PriceMultiplier),
                Db.Output("@CategoryID"));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return Page();
        }

        TempData["Success"] = "The seat category was created.";
        return RedirectToPage("Index");
    }
}
