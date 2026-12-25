namespace TicketApp.Data;

// Every minute, releases the seats of reservations that were not paid in time.
public class ReservationCleaner(Db db, ILogger<ReservationCleaner> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromMinutes(1));
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await db.ExecuteAsync("dbo.sp_ExpireReservations", Db.Output("@ExpiredCount"));
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "Expired reservations could not be released.");
            }
        }
    }
}
