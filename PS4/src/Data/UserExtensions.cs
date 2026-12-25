using System.Security.Claims;

namespace TicketApp.Data;

public static class UserExtensions
{
    // The ID always comes from the login cookie, never from the page or the URL.
    public static int Id(this ClaimsPrincipal user) =>
        int.Parse(user.FindFirstValue(ClaimTypes.NameIdentifier)!);

    // For lists that several roles use: NULL means "all records" and is only for administrators.
    // Everyone else gets only the records that belong to them.
    public static int? OwnerFilter(this ClaimsPrincipal user) =>
        user.IsInRole("Admin") ? null : user.Id();
}
