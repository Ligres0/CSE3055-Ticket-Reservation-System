using System.Data;
using Microsoft.Data.SqlClient;

namespace TicketApp.Data;

// The only class that talks to SQL Server. Values are always sent as parameters.
public class Db(IConfiguration configuration)
{
    private readonly string _connectionString =
        configuration.GetConnectionString("Default")
        ?? throw new InvalidOperationException("Connection string 'Default' is missing.");

    // Reads a view, a table function or the result set of a procedure.
    public async Task<List<T>> QueryAsync<T>(
        string sql, Func<SqlDataReader, T> map, params SqlParameter[] parameters)
    {
        await using var connection = new SqlConnection(_connectionString);
        await using var command = new SqlCommand(sql, connection);
        command.Parameters.AddRange(parameters);

        try
        {
            await connection.OpenAsync();
            var rows = new List<T>();
            await using var reader = await command.ExecuteReaderAsync();
            while (await reader.ReadAsync())
                rows.Add(map(reader));
            return rows;
        }
        catch (SqlException ex) when (RuleMessage(ex) is { } message)
        {
            throw new RuleException(message);
        }
    }

    // Runs a procedure that changes data. Output parameters can be read afterwards.
    public async Task ExecuteAsync(string procedure, params SqlParameter[] parameters)
    {
        await using var connection = new SqlConnection(_connectionString);
        await using var command = new SqlCommand(procedure, connection) { CommandType = CommandType.StoredProcedure };
        command.Parameters.AddRange(parameters);

        try
        {
            await connection.OpenAsync();
            await command.ExecuteNonQueryAsync();
        }
        catch (SqlException ex) when (RuleMessage(ex) is { } message)
        {
            throw new RuleException(message);
        }
    }

    // Parameters with the same types as in the database. An empty value is sent as NULL.
    public static SqlParameter Int(string name, int? value) =>
        new(name, SqlDbType.Int) { Value = (object?)value ?? DBNull.Value };

    // Size is the length of the NVARCHAR column; -1 means NVARCHAR(MAX).
    public static SqlParameter Text(string name, int size, string? value) =>
        new(name, SqlDbType.NVarChar, size) { Value = (object?)value ?? DBNull.Value };

    public static SqlParameter Money(string name, decimal? value) => Decimal(name, 12, 2, value);

    public static SqlParameter Decimal(string name, byte precision, byte scale, decimal? value) =>
        new(name, SqlDbType.Decimal) { Precision = precision, Scale = scale, Value = (object?)value ?? DBNull.Value };

    public static SqlParameter Date(string name, DateTime? value) =>
        new(name, SqlDbType.DateTime2) { Scale = 0, Value = (object?)value ?? DBNull.Value };

    public static SqlParameter Output(string name) =>
        new(name, SqlDbType.Int) { Direction = ParameterDirection.Output };

    // Returns a text for the user when the database rejected the operation.
    // Any other error (for example a lost connection) returns null and goes to the error page.
    private static string? RuleMessage(SqlException ex) => ex.Number switch
    {
        >= 50000 => ex.Errors[0].Message,                       // THROW in our procedures and triggers
        547 => "The values break a rule, or the record is still used by other records.",
        2601 or 2627 => "A record with the same values already exists.",
        1205 => "Another user changed the same data at the same time. Please try again.",
        _ => null
    };
}

// The database rejected the operation and rolled it back.
public class RuleException(string message) : Exception(message);

public static class ReaderExtensions
{
    // Reads a column by name; a database NULL becomes null.
    public static T? Get<T>(this SqlDataReader reader, string column)
    {
        var value = reader[column];
        return value is DBNull ? default : (T)value;
    }
}
