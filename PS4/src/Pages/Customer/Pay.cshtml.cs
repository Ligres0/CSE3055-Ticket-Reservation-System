using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using TicketApp.Data;

namespace TicketApp.Pages.Customer;

public class PayModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }
    [BindProperty] public string Method { get; set; } = "CreditCard";

    public List<CustomerTicket> Tickets { get; private set; } = [];
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        // Another customer's reservation is not in this list, so it gives "not found".
        Tickets = (await db.TicketsOfAsync(User.Id())).Where(t => t.ReservationId == Id).ToList();
        return Tickets.Count == 0 ? NotFound() : Page();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        await OnGetAsync();
        if (Tickets.Count == 0)
            return NotFound();

        try
        {
            // The amount is read from the database, not from the page.
            await db.ExecuteAsync("dbo.sp_CompletePayment",
                new SqlParameter("@CustomerID", User.Id()),
                new SqlParameter("@ReservationID", Id),
                new SqlParameter("@PaymentAmount", Tickets[0].Total),
                new SqlParameter("@PaymentMethod", Method),
                new SqlParameter("@TransactionReference", $"WEB-{Guid.NewGuid():N}"),
                Db.Output("@PaymentID"));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return await OnGetAsync();
        }

        TempData["Success"] = "Payment completed. Your tickets are ready.";
        return RedirectToPage("/Customer/Tickets");
    }
}
