namespace TicketApp.Data;

public record BookableSession(int Id, int EventId, string EventName, string Venue, string Hall,
                              DateTime Starts, DateTime Ends, decimal LowestPrice);

public static class BookableSessions
{
    public static async Task<List<BookableSession>> SearchAsync(this Db db, string? keyword = null)
    {
        const int pageSize = 100;
        var rows = new List<BookableSession>();
        for (var page = 1; ; page++)
        {
            var batch = await db.QueryAsync("""
                EXEC dbo.sp_SearchEventSessions @Keyword = @Keyword, @PageNumber = @PageNumber, @PageSize = @PageSize
                """,
                r => (Session: new BookableSession(
                    r.Get<int>("SessionID"), r.Get<int>("EventID"), r.Get<string>("EventName")!,
                    r.Get<string>("VenueName")!, r.Get<string>("HallName")!,
                    r.Get<DateTime>("StartDateTime"), r.Get<DateTime>("EndDateTime"),
                    r.Get<decimal>("LowestPrice")), Total: r.Get<long>("TotalMatches")),
                Db.Text("@Keyword", 150, keyword), Db.Int("@PageNumber", page), Db.Int("@PageSize", pageSize));

            rows.AddRange(batch.Select(row => row.Session));
            if (batch.Count < pageSize || (long)page * pageSize >= batch[0].Total)
                break;
        }

        return rows.DistinctBy(row => row.Id).OrderBy(row => row.Starts).ThenBy(row => row.Id).ToList();
    }
}
