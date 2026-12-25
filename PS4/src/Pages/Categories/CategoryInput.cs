using System.ComponentModel.DataAnnotations;

namespace TicketApp.Pages.Categories;

// The form fields that the create and edit pages share.
public class CategoryInput
{
    [Required]
    public string Tier { get; set; } = "Standard";

    [StringLength(80)]
    public string Name { get; set; } = "";

    [StringLength(500)]
    public string Description { get; set; } = "";

    [Required, Display(Name = "Price multiplier"), Range(typeof(decimal), "0", "9999")]
    public decimal? PriceMultiplier { get; set; }
}
