using System.ComponentModel.DataAnnotations;

namespace TicketApp.Pages.Venues;

// The form fields that the create and edit pages share.
public class VenueInput
{
    [StringLength(150)]
    public string Name { get; set; } = "";

    [StringLength(200)]
    public string Street { get; set; } = "";

    [StringLength(100)]
    public string District { get; set; } = "";

    [StringLength(100)]
    public string City { get; set; } = "";

    [StringLength(10), Display(Name = "Postal code")]
    public string PostalCode { get; set; } = "";

    [StringLength(20), Display(Name = "Contact phone")]
    public string Phone { get; set; } = "";
}
