using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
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
        try
        {
            await db.ExecuteAsync("dbo.sp_ProcessRefund",
                new SqlParameter("@AdminID", User.Id()),
                new SqlParameter("@RefundID", refundId),
                new SqlParameter("@Decision", (object?)decision ?? DBNull.Value));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            await OnGetAsync();
            return Page();
        }

        TempData["Success"] = decision == "Approve"
            ? "Refund approved. The seat is on sale again if the full price was refunded."
            : "Refund request rejected.";
        return RedirectToPage();
    }
}
