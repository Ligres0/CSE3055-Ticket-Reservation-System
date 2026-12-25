using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.ModelBinding;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.AspNetCore.Mvc.Rendering;
using Microsoft.AspNetCore.WebUtilities;
using TicketApp.Data;

namespace TicketApp.Pages.Customer;

[BindProperties(SupportsGet = true)]
public class SearchModel(Db db) : PageModel
{
    private const int PageSize = 10;

    public string? Keyword { get; set; }
    public string? City { get; set; }
    public string? Type { get; set; }
    public int? Genre { get; set; }
    [DataType(DataType.Date)] public DateTime? From { get; set; }
    [DataType(DataType.Date)] public DateTime? To { get; set; }
    [Display(Name = "Highest price")] public decimal? MaxPrice { get; set; }
    public string? Sort { get; set; } = "Date-ASC";
    public int PageNumber { get; set; } = 1;

    public record Row(int SessionId, string EventName, string Type, string Genre, string City,
                      string Venue, DateTime Starts, decimal Price, long Total);

    [BindNever] public List<Row> Rows { get; private set; } = [];
    [BindNever] public List<SelectListItem> Cities { get; private set; } = [];
    [BindNever] public List<SelectListItem> Genres { get; private set; } = [];

    public long Total => Rows.Count == 0 ? 0 : Rows[0].Total;
    public int PageCount => (int)Math.Ceiling(Total / (double)PageSize);

    public async Task OnGetAsync()
    {
        Cities = await db.QueryAsync("SELECT DISTINCT City FROM dbo.vw_VenueList ORDER BY City",
            r => new SelectListItem(r.Get<string>("City"), r.Get<string>("City")));
        Genres = await db.QueryAsync("SELECT GenreID, GenreName, EventType FROM dbo.vw_GenreList ORDER BY EventType, GenreName",
            r => new SelectListItem($"{r.Get<string>("GenreName")} ({r.Get<string>("EventType")})", r.Get<int>("GenreID").ToString()));

        if (!ModelState.IsValid)
            return;

        var sort = (Sort ?? "Date-ASC").Split('-');
        try
        {
            Rows = await db.QueryAsync("""
                EXEC dbo.sp_SearchEventSessions @Keyword, @City, @EventType, @GenreID, @FromDateTime,
                     @ToDateTime, @MaxPrice, @SortBy, @Direction, @PageNumber, @PageSize
                """,
                r => new Row(
                    r.Get<int>("SessionID"), r.Get<string>("EventName")!, r.Get<string>("EventType")!,
                    r.Get<string>("GenreName")!, r.Get<string>("City")!, r.Get<string>("VenueName")!,
                    r.Get<DateTime>("StartDateTime"), r.Get<decimal>("LowestPrice"), r.Get<long>("TotalMatches")),
                ("@Keyword", Keyword), ("@City", City), ("@EventType", Type), ("@GenreID", Genre),
                ("@FromDateTime", From), ("@ToDateTime", To?.AddDays(1)), ("@MaxPrice", MaxPrice),
                ("@SortBy", sort[0]), ("@Direction", sort.ElementAtOrDefault(1)),
                ("@PageNumber", PageNumber), ("@PageSize", PageSize));
        }
        catch (RuleException ex)
        {
            ModelState.AddModelError("", ex.Message);
        }
    }

    // The same search on another page.
    public string PageUrl(int page)
    {
        var query = Request.Query
            .Where(q => q.Key != nameof(PageNumber))
            .ToDictionary(q => q.Key, q => (string?)q.Value.ToString());
        query[nameof(PageNumber)] = page.ToString();
        return QueryHelpers.AddQueryString("/Customer/Search", query);
    }
}
