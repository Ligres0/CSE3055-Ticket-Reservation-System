using System.ComponentModel.DataAnnotations;
using System.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using TicketApp.Data;

namespace TicketApp.Pages;

[AllowAnonymous]
public class RegisterModel(Db db) : PageModel
{
    [BindProperty, Required, StringLength(50), Display(Name = "First name")]
    public string FirstName { get; set; } = "";

    [BindProperty, Required, StringLength(50), Display(Name = "Last name")]
    public string LastName { get; set; } = "";

    [BindProperty, Required, EmailAddress, StringLength(254)]
    public string Email { get; set; } = "";

    [BindProperty, Required, StringLength(128, MinimumLength = 8), DataType(DataType.Password)]
    public string Password { get; set; } = "";

    [BindProperty, Required, DataType(DataType.Password), Compare(nameof(Password)), Display(Name = "Confirm password")]
    public string ConfirmPassword { get; set; } = "";

    [BindProperty, Required, DataType(DataType.Date), Display(Name = "Date of birth")]
    public DateTime? DateOfBirth { get; set; }

    [BindProperty, Required, StringLength(200), Display(Name = "Billing street")]
    public string Street { get; set; } = "";

    [BindProperty, Required, StringLength(100), Display(Name = "Billing district")]
    public string District { get; set; } = "";

    [BindProperty, Required, StringLength(100), Display(Name = "Billing city")]
    public string City { get; set; } = "";

    [BindProperty, Required, StringLength(10), Display(Name = "Postal code")]
    public string PostalCode { get; set; } = "";

    [BindProperty, Required, StringLength(20), Display(Name = "Phone number")]
    public string Phone { get; set; } = "";

    [BindProperty, Required, StringLength(10), Display(Name = "Preferred event type")]
    public string PreferredEventType { get; set; } = "Both";

    [BindProperty, Display(Name = "Referring customer ID (optional)")]
    public int? ReferrerCustomerId { get; set; }

    public string? Error { get; private set; }

    public IActionResult OnGet() => User.Identity?.IsAuthenticated == true ? RedirectToPage("/Index") : Page();

    public async Task<IActionResult> OnPostAsync()
    {
        if (User.Identity?.IsAuthenticated == true)
            return RedirectToPage("/Index");

        if (PreferredEventType is not ("Concert" or "Theater" or "Both"))
            ModelState.AddModelError(nameof(PreferredEventType), "Choose a valid event type.");
        if (!ModelState.IsValid)
            return Page();

        var customerId = Db.Output("@CustomerID");
        try
        {
            await db.ExecuteAsync("dbo.sp_RegisterCustomer",
                Db.Text("@FirstName", 50, FirstName),
                Db.Text("@LastName", 50, LastName),
                Db.Text("@Email", 254, Email),
                Db.Text("@PasswordHash", 255, PasswordHasher.Hash(Password)),
                new SqlParameter("@DateOfBirth", SqlDbType.Date) { Value = DateOfBirth!.Value.Date },
                Db.Text("@BillingStreet", 200, Street),
                Db.Text("@BillingDistrict", 100, District),
                Db.Text("@BillingCity", 100, City),
                Db.Text("@BillingPostalCode", 10, PostalCode),
                Db.Text("@PreferredEventType", 10, PreferredEventType),
                Db.Text("@PhoneNumber", 20, Phone),
                customerId,
                Db.Int("@ReferrerCustomerID", ReferrerCustomerId));
        }
        catch (RuleException ex)
        {
            Error = ex.Message;
            return Page();
        }

        TempData["Success"] = $"Customer account #{customerId.Value} created. Log in with your email and password.";
        return RedirectToPage("/Login");
    }
}
