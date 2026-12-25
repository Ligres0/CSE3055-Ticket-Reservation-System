using System.ComponentModel.DataAnnotations;
using System.Data;
using System.Globalization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.AspNetCore.Mvc.Rendering;
using Microsoft.Data.SqlClient;
using TicketApp.Data;

namespace TicketApp.Pages.Admin;

public class CommissionsModel(Db db) : PageModel
{
    [BindProperty, Required, Range(1, int.MaxValue), Display(Name = "Organizer")]
    public int? OrganizerId { get; set; }

    [BindProperty, Display(Name = "Commission rate (%)")]
    public string? CommissionRate { get; set; }

    public List<SelectListItem> Organizers { get; private set; } = [];
    public string? Error { get; private set; }

    public async Task OnGetAsync() =>
        Organizers = await db.QueryAsync("""
            SELECT DISTINCT OrganizerID, OrganizationName
            FROM dbo.vw_EventList
            ORDER BY OrganizationName, OrganizerID
            """,
            r => new SelectListItem(
                $"{r.Get<string>("OrganizationName")} (#{r.Get<int>("OrganizerID")})",
                r.Get<int>("OrganizerID").ToString()));

    public async Task<IActionResult> OnPostAsync()
    {
        decimal? rate = null;
        if (!string.IsNullOrWhiteSpace(CommissionRate))
        {
            var input = CommissionRate.Trim().Replace(',', '.');
            if (!decimal.TryParse(input, NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture, out var parsed)
                || parsed < 0 || parsed > 100 || decimal.Round(parsed, 2) != parsed)
                ModelState.AddModelError(nameof(CommissionRate), "Enter a rate from 0 to 100 with at most two decimal places.");
            else
                rate = parsed;
        }

        if (!ModelState.IsValid)
        {
            await OnGetAsync();
            return Page();
        }

        var settled = Db.Output("@SettledCount");
        var total = new SqlParameter("@TotalCommission", SqlDbType.Decimal)
        {
            Precision = 19,
            Scale = 2,
            Direction = ParameterDirection.Output
        };

        try
        {
            await db.ExecuteAsync("dbo.sp_SettleCommissions",
                Db.Int("@AdminID", User.Id()),
                Db.Int("@OrganizerID", OrganizerId),
                settled,
                total,
                Db.Decimal("@CommissionRate", 5, 2, rate));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            await OnGetAsync();
            return Page();
        }

        TempData["Success"] = $"Settled {settled.Value} commissions. Total commission: {((decimal)total.Value).ToString("C")}.";
        return RedirectToPage();
    }
}
