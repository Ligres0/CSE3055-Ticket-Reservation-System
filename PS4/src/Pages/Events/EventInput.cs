using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc.Rendering;
using TicketApp.Data;

namespace TicketApp.Pages.Events;

// The form fields that the create and edit pages share.
public class EventInput
{
    [StringLength(150)]
    public string Name { get; set; } = "";

    [Required, Display(Name = "Genre")]
    public int? GenreId { get; set; }

    [StringLength(1000)]
    public string Description { get; set; } = "";

    [Required, Display(Name = "Duration in minutes"), Range(1, 1440)]
    public int? Duration { get; set; }

    [Required, Display(Name = "Base price (TL)"), Range(typeof(decimal), "0", "1000000")]
    public decimal? BasePrice { get; set; }

    public static Task<List<SelectListItem>> GenresAsync(Db db) =>
        db.QueryAsync("SELECT GenreID, GenreName, EventType FROM dbo.vw_GenreList ORDER BY EventType, GenreName",
            r => new SelectListItem($"{r.Get<string>("GenreName")} ({r.Get<string>("EventType")})", r.Get<int>("GenreID").ToString()));
}
