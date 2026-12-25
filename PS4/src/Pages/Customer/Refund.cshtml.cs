using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using TicketApp.Data;

namespace TicketApp.Pages.Customer;

public class RefundModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }

    [BindProperty, StringLength(500)]
    [Required(ErrorMessage = "Write a short reason.")]
    public string Reason { get; set; } = "";

    public CustomerTicket? Ticket { get; private set; }
    public string? Error { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        ModelState.Clear();
        return await LoadAsync();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        if (!ModelState.IsValid)
            return await LoadAsync();

        try
        {
            await db.ExecuteAsync("dbo.sp_RequestRefund",
                new SqlParameter("@CustomerID", User.Id()),
                new SqlParameter("@TicketID", Id),
                new SqlParameter("@RefundReason", Reason),
                Db.Output("@RefundID"));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return await LoadAsync();
        }

        TempData["Success"] = "Your refund request was sent.";
        return RedirectToPage("/Customer/Tickets");
    }

    private async Task<IActionResult> LoadAsync()
    {
        Ticket = (await db.TicketsOfAsync(User.Id())).FirstOrDefault(t => t.TicketId == Id);
        return Ticket is null ? NotFound() : Page();
    }
}
