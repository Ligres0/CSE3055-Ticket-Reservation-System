namespace TicketApp.Data;

public record Account(int UserId, string Name, string Role, string PasswordHash);

public static class Accounts
{
    // P13 returns only active accounts, so an inactive or unknown email gives null.
    public static async Task<Account?> FindAccountAsync(this Db db, string email) =>
        (await db.QueryAsync("EXEC dbo.sp_GetLoginUser @Email",
            r => new Account(
                r.Get<int>("UserID"),
                r.Get<string>("FirstName") + " " + r.Get<string>("LastName"),
                r.Get<string>("UserRole")!,
                r.Get<string>("PasswordHash")!),
            Db.Text("@Email", 254, email))).SingleOrDefault();
}
