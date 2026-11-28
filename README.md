# Render a report to PDF with Narity Reporter

Run this .NET 10 example on Windows, Linux, or macOS.
It renders `order-summary.rpt`, a Crystal report containing three fictional orders and a total.
The report includes its saved data.
No database or SAP runtime is required for the sample.

## Get the SDK

Install the .NET 10 SDK. This project restores `Narity.Reporter` 0.33.1 from NuGet.org.

The example's MIT licence covers its code and fictional sample. The Reporter SDK has separate commercial terms.

## Render the sample

Run these commands from the example folder:

```sh
dotnet restore --packages ./packages-cache
dotnet run --no-restore
```

Open `out.pdf`. Expect one page titled **Order summary**, containing ORD-1001, ORD-1002, and ORD-1003.
The total is 444.50.
Compare it with `expected.pdf`.
The SAP Crystal Reports runtime authored the sample and generated `expected.pdf` from its saved data.
Both files come from Reporter's [synthetic order summary](https://github.com/narityco/reporter/tree/main/samples/synthetic-order-summary).
The sample contains invented data and no customer records.
Reporter adds a watermark until you [activate a Reporter licence](https://reporter.narity.com/licence.html).

## Render your own Crystal report

Keep your report on your machine. Pass the path to an `.rpt` file saved with data:

```sh
dotnet run --no-restore -- /path/to/report.rpt
```

On Windows, pass a Windows path instead. The command writes `out.pdf` in the current directory.
It uses the report's saved rows and saved parameter values.
Compare the result with the PDF from Crystal using the same data and parameters.

Reports without saved data need a database provider or rows supplied by your application.
SQL Command reports need supplied rows.
The SDK targets .NET 10. It cannot be referenced directly from earlier .NET applications.
Reporter is in preview. Check fonts, pagination, formulas, subreports, and totals before replacing a reporting workload.

## Run on Linux with Docker

Use a Linux container engine and run:

```sh
docker build -t reporter-first-pdf .
docker run --rm -v "$PWD:/work" reporter-first-pdf
```

Run the Docker commands from a POSIX shell, such as Bash or zsh.
The mounted folder receives `out.pdf`.
To render your saved report, put it in that folder and append its filename:

```sh
docker run --rm -v "$PWD:/work" reporter-first-pdf report.rpt
```

The default image includes ICU and Reporter includes fallback fonts.
Supply the report's original fonts when their licences allow it, then repeat your output comparison on Linux.

## Next steps

- [Data providers and supplied rows](https://reporter.narity.com/examples.html?utm_source=example&utm_medium=repository&utm_campaign=discoverability#database-providers)
- [Compatibility and known limitations](https://reporter.narity.com/compatibility.html)
- [Fonts and Linux containers](https://reporter.narity.com/crystal-reports-linux-docker.html)
- [SDK licence terms](https://reporter.narity.com/licence.html)
