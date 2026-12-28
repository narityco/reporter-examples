# Render a report to PDF with Narity Reporter

Run these .NET 10 examples on Windows, Linux, or macOS.
The examples render `order-summary.rpt`, a Crystal report containing three fictional orders and a total.
Choose saved data, application-provided data, or a live database.
No SAP runtime is required.

## Get the SDK

Install the .NET 10 SDK.
The projects restore the exact `Narity.Reporter` version in `FirstPdf.csproj` from NuGet.org.
They use the project-local `nuget.config` and `packages-cache/public` cache.

The example's MIT licence covers its code and fictional sample. The Reporter SDK has separate commercial terms.

## Render the sample with saved data

The [sample program](Program.cs) uses the fluent API in Reporter 0.37.0.
To render a report with saved data from your application, use these calls.

```csharp
using Reporter;

Report.Open("order-summary.rpt").WithSavedData().SavePdf("out.pdf");
```

Run these commands from the example folder:

```sh
dotnet restore FirstPdf.csproj
dotnet run --project FirstPdf.csproj --no-restore
```

Open `out.pdf`. Expect one page titled **Order summary**, containing ORD-1001, ORD-1002, and ORD-1003.
The total is 444.50.
Compare the layout and values with [expected.pdf](expected.pdf).
Reporter rendered it from `order-summary.rpt` without a licence, so it carries the `UNLICENSED COPY` watermark.
The SAP Crystal Reports runtime authored [order-summary.rpt](order-summary.rpt).
To compare with Crystal's own output, open [the Crystal reference PDF](https://reporter.narity.com/assets/order-summary.crystal.pdf).
The sample contains invented data and no customer records.

### Activate the SDK

Without a valid licence, Reporter adds an `UNLICENSED COPY` watermark.
For clean output, [request a licence](https://reporter.narity.com/portal.html). We send `reporter.lic` by email.
Set `REPORTER_LICENSE` to the file's path at runtime. For example, in Bash or zsh:

```sh
export REPORTER_LICENSE=/path/to/reporter.lic
```

In PowerShell:

```powershell
$env:REPORTER_LICENSE = 'C:\path\reporter.lic'
```

Keep the licence file private. Do not commit it or copy it into a container image.
The same activation works for all examples.

### Render your own saved-data report

Keep your report on your machine. Pass the path to an `.rpt` file saved with data:

```sh
dotnet run --project FirstPdf.csproj --no-restore -- /path/to/report.rpt
```

On Windows, pass a Windows path instead.
The command writes `out.pdf` in the current directory, replacing the previous example output.
It uses the report's saved rows and saved parameter values.
Compare the result with the PDF from Crystal using the same data and parameters.

### Inspect the report as JSON

The SDK can convert the binary report into a JSON report definition:

```csharp
using Reporter.Model;
using Reporter.Rpt;

ReportModel model = ReportModelBuilder.FromRpt("order-summary.rpt");
File.WriteAllText("order-summary.json", ReportModel.ToJson(model));
```

See [order-summary.json](order-summary.json), verified with Reporter 0.37.0.
It contains the report's layout, field definitions, summaries, and saved rows.
The examples still load the original RPT file.

## Export the sample to Excel

Run the Excel example from the example folder:

```sh
dotnet run --project excel/ExcelExport.csproj
```

The example renders the saved data and writes two workbooks in the current directory:

- `out.xlsx` keeps the report layout, with one worksheet for each page.
  Expect one worksheet, **Page 1**, with the three orders and the 444.50 total.
- `data.xlsx` contains the report's rows on one **Data** worksheet.
  Each field has a column, and the amounts are numbers.

The console prints the number of page worksheets and data rows.
It also prints any export warnings, such as `OverlappingCells` or `NumericPrecision`.
The sample produces no warnings.
You do not need to install Excel. Open the files in Excel or another spreadsheet application.
Without a licence, every worksheet carries an `UNLICENSED COPY` mark.

## Render the sample with application-provided data

Run the provided-data example from the example folder:

```sh
dotnet run --project provided/ProvidedPdf.csproj
```

Open `out.pdf`. Expect two different orders and a total of 191.34.
The example loads the same `order-summary.rpt` report definition.
It replaces the saved rows with data supplied by the application. No database is required.

The example constructs a `SavedRows` value with the three report fields.
Use qualified column names, such as `ORDERS.AMOUNT`, in the report's schema.
Format numeric values as strings using the invariant culture.
The custom `IRowSource` returns those rows to `ReportDataBinder`.
The binder applies the report's record selection because the source sets `SelectionApplied` to `false`.
Reporter calculates the total from the supplied rows.

### Supply a DataTable

Use `DataTableRowSource` when migrating Crystal Reports applications that pass a `DataTable` to `ReportDocument.SetDataSource`.

```sh
dotnet run --project datatable/DataTablePdf.csproj
```

Open `out.pdf`. Expect the same two application-provided orders and total of 191.34.
The example loads `order-summary.rpt` without using its saved rows.
Create a `System.Data.DataTable` with the report's table alias, `ORDERS`.
Use the report's unqualified field names as column names, such as `AMOUNT`.
Supply typed .NET values, including decimal amounts.
`DataTableRowSource` passes the rows to `ReportDataBinder`, which applies record selection.
This source supports single-table reports without subreports and does not execute SQL expressions.
For reports with joins, multiple tables, or subreports, implement a custom `IRowSource`.
Starting with 0.36.0, supply columns used only by group selection, including those referenced through named formulas.
The binder retains these columns even when the report does not display them.

## Render the sample with live database data

The database example uses the same fictional report and fetches rows from the selected database provider.
The core SDK excludes the optional providers and their drivers.

### Set up the providers

The database project references the four optional adapter packages from NuGet.org:

- `Narity.Reporter.Db.Postgres`
- `Narity.Reporter.Db.Oracle`
- `Narity.Reporter.Db.Sqlite`
- `Narity.Reporter.Db.SqlServer`

Each adapter restores the matching core SDK and its database driver.
Restore and build the database project:

```sh
dotnet restore database/DatabasePdf.csproj
dotnet build database/DatabasePdf.csproj --no-restore
```

No manual DLL installation is required.
For your own project, install only the adapter package for your database.
The 0.37.0 SQL Server adapter restores its required Microsoft.Bcl.Cryptography dependency automatically.

### Run SQLite without a server

```sh
dotnet run --project database/DatabasePdf.csproj --no-restore -- sqlite-sample
```

This mode creates a private in-memory SQLite database and loads the fictional rows from `database/seed/sqlite.sql`.
It discards the database when the run ends. It does not create or change an existing database file.
Open `out.pdf`. Expect the same three orders and total. Live query row order can differ from saved data.

### Run against a test database

Choose a new, empty test database or schema. Run the matching seed script with your database client.
Each script creates and populates one new `ORDERS` table in a single statement.
If that table already exists, the statement fails without changing its rows.
Do not run the script in a schema containing an existing `ORDERS` table.

| Mode | Seed script | Setup |
| --- | --- | --- |
| `postgres` | [postgres.sql](database/seed/postgres.sql) | Run in a test schema on the connection's search path. Keep the quoted uppercase names. |
| `oracle` | [oracle.sql](database/seed/oracle.sql) | Run in the connected test user's schema. |
| `sqlite` | [sqlite.sql](database/seed/sqlite.sql) | Run in a new SQLite database file. The example opens the existing file read-only. |
| `sqlserver` | [sqlserver.sql](database/seed/sqlserver.sql) | Run in a test database and the user's default schema. |

Give the rendering account read-only access to the new table.
Make `ORDERS` available without a schema prefix.
Configure the rendering account's search path, current schema or synonym, or default schema.
Set `REPORTER_DB_CONNECTION` to your driver's connection string in your local secret store or shell.
Do not pass the connection string as a command-line argument or commit it to the repository.
The example does not print connection details or driver exception messages.
SQLite live mode requires an existing database file and never creates one.

Run the command for your provider:

```sh
dotnet run --project database/DatabasePdf.csproj --no-restore -- postgres
dotnet run --project database/DatabasePdf.csproj --no-restore -- oracle
dotnet run --project database/DatabasePdf.csproj --no-restore -- sqlite
dotnet run --project database/DatabasePdf.csproj --no-restore -- sqlserver
```

Each run fetches live rows and writes `out.pdf` in the current directory.
Check that the three orders and total match the sample values:

| ID | Customer | Amount |
| --- | --- | ---: |
| ORD-1001 | Example Orchard | 125.00 |
| ORD-1002 | Sample Workshop | 79.50 |
| ORD-1003 | Demo Bakery | 240.00 |
| | Total | 444.50 |

### Render your own database report

Use a test database with the tables and columns your report declares.
Pass the report path after the provider name, then supply any required report parameters in `NAME=VALUE` form.
For example:

```sh
dotnet run --project database/DatabasePdf.csproj --no-restore -- postgres /path/to/report.rpt 'Period=2026'
```

Replace `Period` with your report's parameter name and supply its value. The fictional sample has no parameters.
Repeat a name for a multi-value parameter. Quote values containing spaces according to your shell.
The database example resolves supplied parameters and does not reuse saved parameter values.
It demonstrates ordinary table-backed reports; it does not configure a stored procedure callback.
See [database providers and supplied rows](https://reporter.narity.com/examples.html#database-providers) for other integrations.

## Serve PDFs from ASP.NET Core

Run the web example from the example folder:

```sh
dotnet run --project web/WebPdf.csproj
```

Open `http://localhost:5000/order-summary.pdf` in a browser.
If the console shows a different address, use that address instead.
The browser downloads `order-summary.pdf`, which contains the same orders and total as `out.pdf`.
The application parses the report once at startup and renders a new PDF for each request.
Press Ctrl+C to stop the server.
To serve live data and validate request parameters, see [Serve a PDF from a web endpoint](https://reporter.narity.com/examples.html#web-endpoint).

## Run on Linux with Docker

Use a Linux container engine to run the saved-data example:

```sh
docker build -t reporter-first-pdf .
docker run --rm -v "$PWD:/work" reporter-first-pdf
```

Run the Docker commands from a POSIX shell, such as Bash or zsh.
The mounted folder receives `out.pdf`.
The image contains only the application and its standard SDK dependencies.
For clean output, mount the licence file read-only at runtime:

```sh
docker run --rm -v "$PWD:/work" \
  -v /path/to/reporter.lic:/run/reporter.lic:ro \
  -e REPORTER_LICENSE=/run/reporter.lic reporter-first-pdf
```

To render your saved report, put it in that folder and append its filename:

```sh
docker run --rm -v "$PWD:/work" reporter-first-pdf report.rpt
```

The default image includes ICU and Reporter includes fallback fonts.
Supply the report's original fonts when their licences allow it, then repeat your output comparison on Linux.

## Check the examples

Run the smoke check from Bash:

```sh
bash scripts/check.sh
```

The check restores and builds all projects.
It runs the saved-data, provided-data, DataTable, Excel, and in-memory SQLite examples in temporary directories.
It checks the PDF text when `pdftotext` is installed and checks input errors without contacting a server.
When `unzip` is installed, it checks the order IDs in `data.xlsx`.
When `curl` is installed, it starts the web example on `127.0.0.1` and downloads the PDF. The check stops the server when it exits.
The check uses port 5199. Set `REPORTER_WEB_PORT` to use a different port.
With the `sqlite3` command, it also checks that a failed seed leaves an existing test table unchanged.
It renders changed fictional values from a disposable database file and checks that the file's rows stay unchanged.
It never creates or seeds a live database.

## Maintain the examples

Reporter's `sdk-export` command with `--examples` generates these files from the published quickstart:

- `Program.cs`, `FirstPdf.csproj`, `nuget.config`
- `Dockerfile`, `.dockerignore`
- `order-summary.rpt`, `expected.pdf`, `LICENSE`

Change their source in Reporter, not in this repository.
The README, `.gitignore`, and nested examples remain maintained here.
The exporter also updates the exact Reporter package versions in the five nested project files.

On each Reporter SDK release, verify that all five exact packages are available on NuGet.org.
Regenerate the shared files and package pins from Reporter.
Run the exporter with `--check` and run `bash scripts/check.sh` in a fresh checkout.
Merge generator changes in Reporter before merging the synced examples.

## Next steps

The SDK targets .NET 10. It cannot be referenced directly from earlier .NET applications.
Reporter is in preview. Check fonts, pagination, formulas, subreports, and totals before replacing a reporting workload.

- [Data providers and supplied rows](https://reporter.narity.com/examples.html?utm_source=example&utm_medium=repository&utm_campaign=discoverability#database-providers)
- [Compatibility and known limitations](https://reporter.narity.com/compatibility.html)
- [Fonts and Linux containers](https://reporter.narity.com/crystal-reports-linux-docker.html)
- [SDK licence terms](https://reporter.narity.com/licence.html)
