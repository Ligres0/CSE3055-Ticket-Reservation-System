using System.ComponentModel.DataAnnotations;
using System.Security.Claims;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages;

[AllowAnonymous]
public class LoginModel(Db db) : PageModel
{
    [BindProperty]
    [Required(ErrorMessage = "Enter your email address.")]
    [EmailAddress(ErrorMessage = "Enter a valid email address.")]
    public string Email { get; set; } = "";

    [BindProperty]
    [Required(ErrorMessage = "Enter your password.")]
    [DataType(DataType.Password)]
    public string Password { get; set; } = "";

    private record Account(int UserId, string Name, string Role, string PasswordHash);

    public IActionResult OnGet() =>
        User.Identity?.IsAuthenticated == true ? RedirectToPage("/Index") : Page();

    public async Task<IActionResult> OnPostAsync(string? returnUrl)
    {
        if (!ModelState.IsValid)
            return Page();

        var accounts = await db.QueryAsync("EXEC dbo.sp_GetLoginUser @Email",
            r => new Account(
                r.Get<int>("UserID"),
                r.Get<string>("FirstName") + " " + r.Get<string>("LastName"),
                r.Get<string>("UserRole")!,
                r.Get<string>("PasswordHash")!),
            ("@Email", Email));

        var account = accounts.SingleOrDefault();
        if (account is null || !PasswordHasher.Verify(Password, account.PasswordHash))
        {
            // The same message for both cases, so the page does not reveal which emails exist.
            ModelState.AddModelError("", "The email or password is not correct.");
            return Page();
        }

        var identity = new ClaimsIdentity(
        [
            new Claim(ClaimTypes.NameIdentifier, account.UserId.ToString()),
            new Claim(ClaimTypes.Name, account.Name),
            new Claim(ClaimTypes.Role, account.Role)
        ], CookieAuthenticationDefaults.AuthenticationScheme);
        await HttpContext.SignInAsync(new ClaimsPrincipal(identity));

        return Url.IsLocalUrl(returnUrl) ? LocalRedirect(returnUrl) : RedirectToPage("/Index");
    }
}
