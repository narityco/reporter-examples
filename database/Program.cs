using System.Data.Common;
using Microsoft.Data.Sqlite;
using Reporter.Db.Oracle;
using Reporter.Db.Postgres;
using Reporter.Db.Sqlite;
using Reporter.Db.SqlServer;
using Reporter.Engine.Data;
using Reporter.Engine.Format;
using Reporter.Engine.Formula;
using Reporter.Engine.Layout;
using Reporter.Engine.Render;
using Reporter.Model;
using Reporter.Rpt;

string mode = args.Length > 0 ? args[0] : string.Empty;
IDbProvider? provider = mode switch
{
    "postgres" => new PostgresProvider(),
    "oracle" => new OracleProvider(),
    "sqlite" or "sqlite-sample" => new SqliteProvider(),
    "sqlserver" => new SqlServerProvider(),
    _ => null,
};
if (provider is null)
{
    Console.Error.WriteLine("Usage: DatabasePdf <postgres|oracle|sqlite|sqlserver|sqlite-sample> [report.rpt] [NAME=VALUE ...]");
    return 1;
}

bool sample = mode == "sqlite-sample";
string? connectionString = sample
    ? new SqliteConnectionStringBuilder
    {
        DataSource = Guid.NewGuid().ToString("N"),
        Mode = SqliteOpenMode.Memory,
        Cache = SqliteCacheMode.Shared,
        Pooling = false,
    }.ConnectionString
    : Environment.GetEnvironmentVariable("REPORTER_DB_CONNECTION");
if (string.IsNullOrWhiteSpace(connectionString))
{
    Console.Error.WriteLine("Set REPORTER_DB_CONNECTION to the connection string for your test database.");
    return 1;
}

string input = args.Length > 1 ? args[1] : Path.Combine(AppContext.BaseDirectory, "order-summary.rpt");
if (!File.Exists(input))
{
    Console.Error.WriteLine("The report file does not exist. Supply the path to a readable .rpt file.");
    return 1;
}

var rawParameters = new List<KeyValuePair<string, string>>();
foreach (string argument in args.Skip(2))
{
    int equals = argument.IndexOf('=');
    if (equals <= 0)
    {
        Console.Error.WriteLine("Supply report parameters in NAME=VALUE form after the report path.");
        return 1;
    }
    rawParameters.Add(new(argument[..equals], argument[(equals + 1)..]));
}

try
{
    // A misspelled live SQLite path must not create an empty database file.
    if (mode == "sqlite")
    {
        connectionString = new SqliteConnectionStringBuilder(connectionString)
        {
            Mode = SqliteOpenMode.ReadOnly,
        }.ConnectionString;
    }

    // Keep this connection open while DbRowSource reads the same private in-memory database.
    // No live mode creates or seeds a database.
    using DbConnection? sampleConnection = sample ? provider.Open(connectionString) : null;
    if (sampleConnection is not null)
    {
        sampleConnection.Open();
        using DbCommand seed = sampleConnection.CreateCommand();
        seed.CommandText = File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "seed", "sqlite.sql"));
        seed.ExecuteNonQuery();
    }

    ReportModel model = ReportModelBuilder.FromRpt(input);
    IReadOnlyDictionary<string, FormulaValue> parameters = ParameterBinding.Resolve(
        model, rawParameters, useSavedValues: false);
    var source = new DbRowSource(
        () => provider.Open(connectionString), provider.Dialect, provider.PrepareCommand, provider.ReadValue);
    model = ReportDataBinder.Bind(model, source, parameters, input);

    PaginatedDocument document = Paginator.Paginate(model, new PdfTextMeasurer(), Locale.EnGb, parameters);
    PdfRenderer.RenderToFile(document, model, "out.pdf");
    Console.WriteLine($"Created {Path.GetFullPath("out.pdf")} ({document.Pages.Count} pages).");
    return 0;
}
catch (Exception)
{
    // Driver exceptions can contain connection details. Never print their messages or inner exceptions.
    Console.Error.WriteLine("Database render failed. Check the report, required parameters, test database connection, and table names. See README.md.");
    return 1;
}
