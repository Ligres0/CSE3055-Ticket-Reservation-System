using Microsoft.AspNetCore.Mvc.RazorPages;
using TicketApp.Data;

namespace TicketApp.Pages.Customer;

public class TicketsModel(Db db) : PageModel
{
    public List<CustomerTicket> Tickets { get; private set; } = [];

    public async Task OnGetAsync() => Tickets = await db.TicketsOfAsync(User.Id());
}
