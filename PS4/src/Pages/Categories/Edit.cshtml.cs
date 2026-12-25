using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Categories;

public class EditModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }
    [BindProperty] public CategoryInput Input { get; set; } = new();
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        var found = (await db.QueryAsync("""
            SELECT CategoryTier, CategoryName, CategoryDescription, PriceMultiplier
            FROM dbo.vw_SeatCategoryList
            WHERE CategoryID = @ID
            """,
            r => new CategoryInput
            {
                Tier = r.Get<string>("CategoryTier")!,
                Name = r.Get<string>("CategoryName")!,
                Description = r.Get<string>("CategoryDescription")!,
                PriceMultiplier = r.Get<decimal>("PriceMultiplier")
            },
            Db.Int("@ID", Id))).FirstOrDefault();
        if (found is null)
            return NotFound();

        Input = found;
        return Page();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        if (!ModelState.IsValid)
            return Page();

        try
        {
            await db.ExecuteAsync("dbo.sp_UpdateSeatCategory",
                Db.Int("@ActorUserID", User.Id()),
                Db.Int("@CategoryID", Id),
                Db.Text("@CategoryTier", 10, Input.Tier),
                Db.Text("@CategoryName", 80, Input.Name),
                Db.Text("@CategoryDescription", 500, Input.Description),
                Db.Decimal("@PriceMultiplier", 8, 4, Input.PriceMultiplier));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return Page();
        }

        TempData["Success"] = "The seat category was updated.";
        return RedirectToPage("Index");
    }
}
