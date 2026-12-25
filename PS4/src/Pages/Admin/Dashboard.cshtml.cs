using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Admin;

public class DashboardModel(Db db) : PageModel
{
    public record EventRow(int EventId, string Name, string Type, int Sold, decimal Gross, long Rank);
    public record CityRow(string City, string Type, int Sold, decimal Gross);
    public record SessionRow(int SessionId, long Issued, decimal Gross);
    public record ReferralRow(int CustomerId, string Name, int? ReferrerId, int RootId, int Level, string Path);

    public List<EventRow> Events { get; private set; } = [];
    public List<CityRow> Cities { get; private set; } = [];
    public List<SessionRow> Sessions { get; private set; } = [];
    public List<ReferralRow> Referrals { get; private set; } = [];
    public string? Error { get; private set; }

    public async Task OnGetAsync() => await LoadAsync();

    public async Task<IActionResult> OnPostExpireAsync()
    {
        var expired = Db.Output("@ExpiredCount");
        try
        {
            await db.ExecuteAsync("dbo.sp_ExpireReservations", expired);
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            await LoadAsync();
            return Page();
        }

        TempData["Success"] = $"Expired reservations processed: {expired.Value}.";
        return RedirectToPage();
    }

    private async Task LoadAsync()
    {
        Events = await db.QueryAsync("""
            SELECT EventID, EventName, EventType, SoldTicketCount, GrossTicketValue, SalesRank
            FROM dbo.vw_EventSalesRanking
            ORDER BY EventType, SalesRank, EventID
            """,
            r => new EventRow(
                r.Get<int>("EventID"), r.Get<string>("EventName")!, r.Get<string>("EventType")!,
                r.Get<int>("SoldTicketCount"), r.Get<decimal>("GrossTicketValue"), r.Get<long>("SalesRank")));

        Cities = await db.QueryAsync("""
            SELECT City, EventType, SoldTicketCount, GrossTicketValue
            FROM dbo.vw_CityEventSales
            ORDER BY CASE WHEN City = N'All Cities' THEN 1 ELSE 0 END, City,
                     CASE WHEN EventType = N'All Types' THEN 1 ELSE 0 END, EventType
            """,
            r => new CityRow(
                r.Get<string>("City")!, r.Get<string>("EventType")!,
                r.Get<int>("SoldTicketCount"), r.Get<decimal>("GrossTicketValue")));

        Sessions = await db.QueryAsync("""
            SELECT SessionID, IssuedTicketCount, GrossSales
            FROM dbo.vw_SessionSalesSummary
            ORDER BY SessionID
            """,
            r => new SessionRow(
                r.Get<int>("SessionID"), r.Get<long>("IssuedTicketCount"), r.Get<decimal>("GrossSales")));

        Referrals = await db.QueryAsync("""
            SELECT CustomerID, FirstName, LastName, ReferrerCustomerID, RootCustomerID,
                   ReferralLevel, ReferralPath
            FROM dbo.vw_CustomerReferralHierarchy
            ORDER BY RootCustomerID, ReferralPath
            """,
            r => new ReferralRow(
                r.Get<int>("CustomerID"), r.Get<string>("FirstName") + " " + r.Get<string>("LastName"),
                r.Get<int?>("ReferrerCustomerID"), r.Get<int>("RootCustomerID"),
                r.Get<int>("ReferralLevel"), r.Get<string>("ReferralPath")!));
    }
}
