using System.Security.Claims;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.Data.SqlClient;

namespace TicketApp.Data;

// Runs on every request of a logged-in user. If the account was made inactive
// or its role changed after the login, the user is logged out.
public class SessionCheck(Db db, ILogger<SessionCheck> logger) : CookieAuthenticationEvents
{
    public override async Task ValidatePrincipal(CookieValidatePrincipalContext context)
    {
        var user = context.Principal!;
        try
        {
            var account = await db.FindAccountAsync(user.FindFirstValue(ClaimTypes.Email) ?? "");
            if (account is not null && account.UserId == user.Id() && user.IsInRole(account.Role))
                return;
        }
        catch (SqlException ex)
        {
            // The database cannot be reached. The page itself then shows the error page.
            logger.LogError(ex, "The account could not be checked.");
            return;
        }

        context.RejectPrincipal();
        await context.HttpContext.SignOutAsync();
    }
}
