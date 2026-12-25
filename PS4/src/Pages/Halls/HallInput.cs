using System.ComponentModel.DataAnnotations;

namespace TicketApp.Pages.Halls;

// The form fields that the create and edit pages share.
public class HallInput
{
    [StringLength(100)]
    public string Name { get; set; } = "";

    [Required]
    public string Type { get; set; } = "Concert";

    [Required, Range(-10, 200)]
    public int? Floor { get; set; }
}
