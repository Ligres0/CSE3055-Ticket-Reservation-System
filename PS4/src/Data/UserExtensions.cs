using System.Security.Claims;

namespace TicketApp.Data;

public static class UserExtensions
{
    // The ID always comes from the login cookie, never from the page or the URL.
    public static int Id(this ClaimsPrincipal user) =>
        int.Parse(user.FindFirstValue(ClaimTypes.NameIdentifier)!);
}
