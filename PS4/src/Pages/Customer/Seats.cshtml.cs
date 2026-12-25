using System.Data;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using TicketApp.Data;

namespace TicketApp.Pages.Customer;

public class SeatsModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }
    [BindProperty] public List<int> Selected { get; set; } = [];

    public record Seat(int Id, string Label, string Row, string Tier, string Category, bool Accessible, decimal Price);

    public string EventName { get; private set; } = "";
    public DateTime Starts { get; private set; }
    public List<Seat> Seats { get; private set; } = [];
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync() => await LoadAsync() ? Page() : NotFound();

    public async Task<IActionResult> OnPostAsync()
    {
        if (!ModelState.IsValid || Selected.Count == 0 || Selected.Distinct().Count() != Selected.Count)
        {
            Error = "Choose at least one valid seat without duplicates.";
            return await OnGetAsync();
        }

        // The request must contain only seats that are offered on this session's page.
        if (!await LoadAsync())
            return NotFound();
        if (Selected.Any(id => Seats.All(seat => seat.Id != id)))
        {
            Error = "One or more selected seats are not available for this session.";
            return Page();
        }

        var reservationId = Db.Output("@ReservationID");
        try
        {
            await db.ExecuteAsync("dbo.sp_CreateReservation",
                Db.Int("@CustomerID", User.Id()),
                Db.Text("@SessionSeatIDs", -1, JsonSerializer.Serialize(Selected)),
                reservationId,
                new SqlParameter("@TotalAmount", SqlDbType.Decimal) { Precision = 12, Scale = 2, Direction = ParameterDirection.Output });
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return await OnGetAsync();
        }

        return RedirectToPage("/Customer/Pay", new { id = (int)reservationId.Value });
    }

    private async Task<bool> LoadAsync()
    {
        var session = (await db.QueryAsync(
            "SELECT EventName, StartDateTime FROM dbo.vw_SessionSeatAvailability WHERE SessionID = @SessionID",
            r => (Name: r.Get<string>("EventName")!, Starts: r.Get<DateTime>("StartDateTime")),
            Db.Int("@SessionID", Id))).FirstOrDefault();
        if (session.Name is null)
            return false;

        (EventName, Starts) = session;
        Seats = [];
        if (!(await db.SearchAsync(EventName)).Any(s => s.Id == Id))
            return true;

        Seats = await db.QueryAsync("""
            SELECT SessionSeatID, SeatLabel, RowNo, CategoryTier, CategoryName, IsAccessible, CurrentPrice
            FROM dbo.fn_AvailableSessionSeats(@SessionID, SYSDATETIME())
            ORDER BY SeatNo
            """,
            r => new Seat(
                r.Get<int>("SessionSeatID"), r.Get<string>("SeatLabel")!, r["RowNo"].ToString()!,
                r.Get<string>("CategoryTier")!, r.Get<string>("CategoryName")!,
                r.Get<bool>("IsAccessible"), r.Get<decimal>("CurrentPrice")),
            Db.Int("@SessionID", Id));
        return true;
    }
}
