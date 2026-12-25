using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Categories;

public class IndexModel(Db db) : PageModel
{
    public record Row(int Id, string Tier, string Name, string Description, decimal Multiplier, int Seats);

    public List<Row> Rows { get; private set; } = [];

    public async Task OnGetAsync()
    {
        Rows = await db.QueryAsync("""
            SELECT CategoryID, CategoryTier, CategoryName, CategoryDescription, PriceMultiplier, SeatCount
            FROM dbo.vw_SeatCategoryList
            ORDER BY PriceMultiplier DESC, CategoryName
            """,
            r => new Row(
                r.Get<int>("CategoryID"), r.Get<string>("CategoryTier")!, r.Get<string>("CategoryName")!,
                r.Get<string>("CategoryDescription")!, r.Get<decimal>("PriceMultiplier"), r.Get<int>("SeatCount")));
    }
}
