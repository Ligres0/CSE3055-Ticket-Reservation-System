using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Admin;

public class RefundsModel(Db db) : PageModel
{
    public record Row(int Id, DateTime Requested, string Customer, string EventName,
                      DateTime Starts, string Reason, decimal Amount);

    public List<Row> Rows { get; private set; } = [];
    public string? Error { get; private set; }

    public async Task OnGetAsync()
    {
        Rows = await db.QueryAsync("""
            SELECT RefundID, RequestDateTime, CustomerName, EventName, StartDateTime, RefundReason, RefundAmount
            FROM dbo.vw_PendingRefunds
            ORDER BY RequestDateTime
            """,
            r => new Row(
                r.Get<int>("RefundID"), r.Get<DateTime>("RequestDateTime"), r.Get<string>("CustomerName")!,
                r.Get<string>("EventName")!, r.Get<DateTime>("StartDateTime"),
                r.Get<string>("RefundReason")!, r.Get<decimal>("RefundAmount")));
    }

    public async Task<IActionResult> OnPostAsync(int refundId, string? decision)
    {
        if (!ModelState.IsValid || refundId <= 0 || decision is not ("Approve" or "Reject"))
        {
            Error = "Choose a valid refund request and decision.";
            await OnGetAsync();
            return Page();
        }

        try
        {
            await db.ExecuteAsync("dbo.sp_ProcessRefund",
                Db.Int("@AdminID", User.Id()),
                Db.Int("@RefundID", refundId),
                Db.Text("@Decision", 10, decision));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            await OnGetAsync();
            return Page();
        }

        TempData["Success"] = decision == "Approve"
            ? "Refund approved successfully."
            : "Refund request rejected.";
        return RedirectToPage();
    }
}
