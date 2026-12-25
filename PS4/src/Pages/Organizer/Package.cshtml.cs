using System.ComponentModel.DataAnnotations;
using System.Globalization;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.AspNetCore.WebUtilities;
using TicketApp.Data;

namespace TicketApp.Pages.Organizer;

public class PackageModel(Db db) : PageModel
{
    [BindProperty, Required, StringLength(150), Display(Name = "Package name")]
    public string Name { get; set; } = "";

    [BindProperty, Required, StringLength(500)]
    public string Description { get; set; } = "";

    [BindProperty, Required, Display(Name = "Discount (%)")]
    public string Discount { get; set; } = "";

    [BindProperty, Required, Display(Name = "Sales start")]
    public DateTime? SalesStart { get; set; }

    [BindProperty, Required, Display(Name = "Sales end")]
    public DateTime? SalesEnd { get; set; }

    [BindProperty] public List<int> SessionIds { get; set; } = [];

    public List<BookableSession> Sessions { get; private set; } = [];
    public string? Error { get; private set; }

    public async Task OnGetAsync() => await LoadAsync();

    private async Task LoadAsync()
    {
        var owned = (await db.QueryAsync("""
            SELECT EventID FROM dbo.vw_EventList
            WHERE OrganizerID = @OrganizerID AND EventStatus = N'Published'
            """, r => r.Get<int>("EventID"), Db.Int("@OrganizerID", User.Id()))).ToHashSet();

        Sessions = (await db.SearchAsync()).Where(s => owned.Contains(s.EventId)).ToList();
    }

    public async Task<IActionResult> OnPostAsync()
    {
        await LoadAsync();

        if (!decimal.TryParse(Discount?.Trim().Replace(',', '.'), NumberStyles.AllowDecimalPoint,
                CultureInfo.InvariantCulture, out var discount)
            || discount < 0 || discount >= 100 || decimal.Round(discount, 2) != discount)
            ModelState.AddModelError(nameof(Discount), "Enter a discount from 0 to 99.99 with at most two decimal places.");

        if (SalesStart.HasValue && SalesEnd.HasValue && SalesStart.Value >= SalesEnd.Value)
            ModelState.AddModelError(nameof(SalesEnd), "The end must be after the start.");

        if (SessionIds.Count < 2 || SessionIds.Distinct().Count() != SessionIds.Count
            || SessionIds.Any(id => Sessions.All(s => s.Id != id)))
            ModelState.AddModelError(nameof(SessionIds), "Choose at least two distinct sessions from your available events.");

        if (!ModelState.IsValid)
            return Page();

        var packageId = Db.Output("@PackageID");
        try
        {
            await db.ExecuteAsync("dbo.sp_CreateTicketPackage",
                Db.Int("@OrganizerID", User.Id()),
                Db.Text("@PackageName", 150, Name),
                Db.Text("@PackageDescription", 500, Description),
                Db.Decimal("@DiscountRate", 5, 2, discount),
                Db.Date("@SalesStartDateTime", SalesStart),
                Db.Date("@SalesEndDateTime", SalesEnd),
                Db.Text("@SessionIDs", -1, JsonSerializer.Serialize(SessionIds)),
                packageId);
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return Page();
        }

        var id = (int)packageId.Value;
        var link = Url.Page("/Customer/Package", values: new { PackageId = id })!;
        foreach (var sessionId in SessionIds)
            link = QueryHelpers.AddQueryString(link, "SessionIds", sessionId.ToString(CultureInfo.InvariantCulture));

        TempData["Success"] = $"Package #{id} was created.";
        TempData["PackageLink"] = link;
        TempData["PackageSessions"] = string.Join(", ", SessionIds);
        return RedirectToPage();
    }
}
