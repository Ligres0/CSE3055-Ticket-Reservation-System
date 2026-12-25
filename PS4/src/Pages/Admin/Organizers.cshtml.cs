using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Admin;

public class OrganizersModel(Db db) : PageModel
{
    public record Row(int Id, string Organization, string TaxNumber, string City,
                      string Name, string Email, DateTime Registered);

    public List<Row> Rows { get; private set; } = [];
    public string? Error { get; private set; }

    public async Task OnGetAsync()
    {
        Rows = await db.QueryAsync("""
            SELECT OrganizerID, OrganizationName, TaxNumber, BusinessCity,
                   FirstName, LastName, Email, RegistrationDate
            FROM dbo.vw_PendingOrganizers
            ORDER BY RegistrationDate, OrganizerID
            """,
            r => new Row(
                r.Get<int>("OrganizerID"), r.Get<string>("OrganizationName")!,
                r.Get<string>("TaxNumber")!, r.Get<string>("BusinessCity")!,
                r.Get<string>("FirstName") + " " + r.Get<string>("LastName"),
                r.Get<string>("Email")!, r.Get<DateTime>("RegistrationDate")));
    }

    public async Task<IActionResult> OnPostAsync(int organizerId, string? decision)
    {
        if (!ModelState.IsValid || organizerId <= 0 || decision is not ("Verified" or "Rejected"))
        {
            Error = "Choose a valid organizer and verification decision.";
            await OnGetAsync();
            return Page();
        }

        try
        {
            await db.ExecuteAsync("dbo.sp_VerifyOrganizer",
                Db.Int("@AdminID", User.Id()),
                Db.Int("@OrganizerID", organizerId),
                Db.Text("@Decision", 12, decision));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            await OnGetAsync();
            return Page();
        }

        TempData["Success"] = decision == "Verified"
            ? "Organizer verified successfully."
            : "Organizer verification rejected.";
        return RedirectToPage();
    }
}
