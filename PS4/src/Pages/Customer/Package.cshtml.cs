using System.ComponentModel.DataAnnotations;
using System.Data;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using TicketApp.Data;

namespace TicketApp.Pages.Customer;

public class PackageModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true), Display(Name = "Package ID")]
    public int? PackageId { get; set; }

    [BindProperty(SupportsGet = true)] public List<int> SessionIds { get; set; } = [];
    [BindProperty] public List<int> Selected { get; set; } = [];

    public record Seat(int Id, string Label, string Category, bool Accessible, decimal Price);
    public record SessionSeats(BookableSession Session, List<Seat> Seats);

    public List<BookableSession> Sessions { get; private set; } = [];
    public List<SessionSeats> Groups { get; private set; } = [];
    public string? Error { get; private set; }

    public async Task OnGetAsync()
    {
        Sessions = await db.SearchAsync();
        if (PackageId.HasValue || SessionIds.Count > 0)
            await LoadSeatsAsync();
    }

    private async Task<bool> LoadSeatsAsync()
    {
        if (PackageId is not > 0)
            ModelState.AddModelError(nameof(PackageId), "Enter a positive package ID.");
        if (SessionIds.Count < 2 || SessionIds.Distinct().Count() != SessionIds.Count
            || SessionIds.Any(id => Sessions.All(s => s.Id != id)))
            ModelState.AddModelError(nameof(SessionIds), "Choose at least two distinct sessions that are currently on sale.");

        if (!ModelState.IsValid)
            return false;

        foreach (var id in SessionIds)
        {
            var session = Sessions.Single(s => s.Id == id);
            var seats = await db.QueryAsync("""
                SELECT SessionSeatID, SeatLabel, CategoryTier, CategoryName, IsAccessible, CurrentPrice
                FROM dbo.fn_AvailableSessionSeats(@SessionID, SYSDATETIME())
                ORDER BY SeatNo
                """,
                r => new Seat(r.Get<int>("SessionSeatID"), r.Get<string>("SeatLabel")!,
                    r.Get<string>("CategoryTier") + ", " + r.Get<string>("CategoryName"),
                    r.Get<bool>("IsAccessible"), r.Get<decimal>("CurrentPrice")),
                Db.Int("@SessionID", id));
            Groups.Add(new SessionSeats(session, seats));
        }

        return true;
    }

    public async Task<IActionResult> OnPostAsync()
    {
        Sessions = await db.SearchAsync();
        if (!await LoadSeatsAsync())
            return Page();

        if (Selected.Count != Groups.Count || Selected.Distinct().Count() != Selected.Count
            || Groups.Any(g => g.Seats.Count(s => Selected.Contains(s.Id)) != 1))
        {
            Error = "Choose exactly one available seat for each selected session.";
            return Page();
        }

        var reservationId = Db.Output("@ReservationID");
        var total = new SqlParameter("@TotalAmount", SqlDbType.Decimal)
        {
            Precision = 12, Scale = 2, Direction = ParameterDirection.Output
        };

        try
        {
            await db.ExecuteAsync("dbo.sp_CreateReservation",
                Db.Int("@CustomerID", User.Id()),
                Db.Text("@SessionSeatIDs", -1, JsonSerializer.Serialize(Selected)),
                reservationId, total,
                Db.Int("@PackageID", PackageId));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return Page();
        }

        return RedirectToPage("/Customer/Pay", new { id = (int)reservationId.Value });
    }
}
