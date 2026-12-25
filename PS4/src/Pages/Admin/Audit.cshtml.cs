using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Admin;

public class AuditModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true), StringLength(128)] public string? Table { get; set; }
    [BindProperty(SupportsGet = true), StringLength(200), Display(Name = "Record key")]
    public string? RecordKey { get; set; }
    [BindProperty(SupportsGet = true)] public string? Operation { get; set; }
    [BindProperty(SupportsGet = true), DataType(DataType.Date)]
    public DateTime? From { get; set; }
    [BindProperty(SupportsGet = true), DataType(DataType.Date)]
    public DateTime? To { get; set; }

    public record Row(DateTime ChangedAt, string TableName, string RecordKey, string Operation,
                      string ChangedBy, string? OldValues, string? NewValues);

    public List<Row> Rows { get; private set; } = [];

    public async Task OnGetAsync()
    {
        if (From.HasValue && To.HasValue && From.Value.Date > To.Value.Date)
            ModelState.AddModelError(nameof(To), "The end date must not be before the start date.");
        if (!string.IsNullOrWhiteSpace(Operation) && Operation is not ("INSERT" or "UPDATE" or "DELETE"))
            ModelState.AddModelError(nameof(Operation), "Choose a valid operation.");
        if (!ModelState.IsValid)
            return;

        // An empty filter is sent as NULL and then matches every row. "To" includes the whole day.
        Rows = await db.QueryAsync("""
            SELECT TOP (200) ChangedAt, TableName, RecordKey, OperationType, ChangedBy, OldValues, NewValues
            FROM dbo.vw_AuditLog
            WHERE (@Table IS NULL OR TableName = @Table)
              AND (@RecordKey IS NULL OR RecordKey = @RecordKey)
              AND (@Operation IS NULL OR OperationType = @Operation)
              AND (@From IS NULL OR ChangedAt >= @From)
              AND (@To IS NULL OR ChangedAt < @To)
            ORDER BY ChangedAt DESC, AuditID DESC
            """,
            r => new Row(
                r.Get<DateTime>("ChangedAt"), r.Get<string>("TableName")!, r.Get<string>("RecordKey")!,
                r.Get<string>("OperationType")!, r.Get<string>("ChangedBy")!,
                r.Get<string>("OldValues"), r.Get<string>("NewValues")),
            Db.Text("@Table", 128, Filter(Table)),
            Db.Text("@RecordKey", 200, Filter(RecordKey)),
            Db.Text("@Operation", 10, Filter(Operation)),
            Db.Date("@From", From?.Date),
            Db.Date("@To", To?.Date == DateTime.MaxValue.Date ? null : To?.Date.AddDays(1)));
    }

    private static string? Filter(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();
}
