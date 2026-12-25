using System.Globalization;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Authorization;
using TicketApp.Data;

var builder = WebApplication.CreateBuilder(args);

// Optional personal settings (for example another SQL Server name); this file is not committed.
builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true);

builder.Services.AddSingleton<Db>();
builder.Services.AddHostedService<ReservationCleaner>();
builder.Services.AddScoped<SessionCheck>();

builder.Services.AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme)
    .AddCookie(options =>
    {
        options.LoginPath = "/Login";
        options.AccessDeniedPath = "/AccessDenied";
        options.ExpireTimeSpan = TimeSpan.FromHours(2);
        options.EventsType = typeof(SessionCheck);
    });

// Every page needs a login unless it is marked with [AllowAnonymous].
builder.Services.AddAuthorizationBuilder()
    .SetFallbackPolicy(new AuthorizationPolicyBuilder().RequireAuthenticatedUser().Build())
    .AddPolicy("Admin", p => p.RequireRole("Admin"))
    .AddPolicy("Organizer", p => p.RequireRole("Organizer"))
    .AddPolicy("Customer", p => p.RequireRole("Customer"))
    .AddPolicy("EventEditors", p => p.RequireRole("Organizer", "Admin"))
    .AddPolicy("VenueEditors", p => p.RequireRole("VenueManager", "Admin"));

// Every folder has a policy, so a new page is protected as soon as it is added there.
// A page with its own policy needs both: the policy of the folder and its own.
builder.Services.AddRazorPages(options =>
{
    options.Conventions.AuthorizeFolder("/Admin", "Admin");
    options.Conventions.AuthorizeFolder("/Customer", "Customer");
    options.Conventions.AuthorizeFolder("/Organizer", "Organizer");
    options.Conventions.AuthorizeFolder("/Categories", "Admin");
    options.Conventions.AuthorizeFolder("/Venues", "VenueEditors");
    options.Conventions.AuthorizePage("/Venues/Create", "Admin");
    options.Conventions.AuthorizePage("/Venues/Delete", "Admin");
    options.Conventions.AuthorizeFolder("/Halls", "VenueEditors");
    options.Conventions.AuthorizeFolder("/Events", "EventEditors");
    options.Conventions.AuthorizePage("/Events/Create", "Organizer");
    options.Conventions.AuthorizePage("/Events/Session", "Organizer");
});

var culture = new CultureInfo("tr-TR");
CultureInfo.DefaultThreadCurrentCulture = culture;
CultureInfo.DefaultThreadCurrentUICulture = culture;

var app = builder.Build();

// Users see a short message; the details only go to the log.
app.UseExceptionHandler("/Error");
app.UseStatusCodePagesWithReExecute("/Error", "?code={0}");

app.UseStaticFiles();
app.UseRouting();
app.UseAuthentication();
app.UseAuthorization();
app.MapRazorPages();

app.Run();
