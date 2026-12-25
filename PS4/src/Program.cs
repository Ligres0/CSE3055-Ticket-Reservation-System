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
    .AddPolicy("VenueManager", p => p.RequireRole("VenueManager"))
    .AddPolicy("Customer", p => p.RequireRole("Customer"));

// Each role has its own folder, so a new page is protected as soon as it is added there.
builder.Services.AddRazorPages(options =>
{
    options.Conventions.AuthorizeFolder("/Admin", "Admin");
    options.Conventions.AuthorizeFolder("/Organizer", "Organizer");
    options.Conventions.AuthorizeFolder("/Venue", "VenueManager");
    options.Conventions.AuthorizeFolder("/Customer", "Customer");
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
