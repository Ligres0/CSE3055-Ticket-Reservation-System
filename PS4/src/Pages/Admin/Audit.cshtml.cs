using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Admin;

public class AuditModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public string? Table { get; set; }
    [BindProperty(SupportsGet = true)] public string? Operation { get; set; }
    [BindProperty(SupportsGet = true), DataType(DataType.Date)] public DateTime? From { get; set; }
    [BindProperty(SupportsGet = true), DataType(DataType.Date)]
    [Range(typeof(DateTime), "2000-01-01", "2100-01-01", ErrorMessage = "Choose a date before 2100.")]
    public DateTime? To { get; set; }

    public record Row(DateTime ChangedAt, string TableName, string RecordKey, string Operation,
                      string ChangedBy, string? OldValues, string? NewValues);

    public List<Row> Rows { get; private set; } = [];

    public async Task OnGetAsync()
    {
        if (!ModelState.IsValid)
            return;

        // An empty filter is sent as NULL and then matches every row. "To" includes the whole day.
        Rows = await db.QueryAsync("""
            SELECT TOP (200) ChangedAt, TableName, RecordKey, OperationType, ChangedBy, OldValues, NewValues
            FROM dbo.vw_AuditLog
            WHERE (@Table IS NULL OR TableName = @Table)
              AND (@Operation IS NULL OR OperationType = @Operation)
              AND (@From IS NULL OR ChangedAt >= @From)
              AND (@To IS NULL OR ChangedAt < @To)
            ORDER BY ChangedAt DESC, AuditID DESC
            """,
            r => new Row(
                r.Get<DateTime>("ChangedAt"), r.Get<string>("TableName")!, r.Get<string>("RecordKey")!,
                r.Get<string>("OperationType")!, r.Get<string>("ChangedBy")!,
                r.Get<string>("OldValues"), r.Get<string>("NewValues")),
            Db.Text("@Table", 128, Table?.Trim()),
            Db.Text("@Operation", 10, Operation),
            Db.Date("@From", From),
            Db.Date("@To", To?.AddDays(1)));
    }
}
