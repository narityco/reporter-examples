using Reporter;
using Reporter.Engine.Format;

string input = args.Length > 0 ? args[0] : Path.Combine(AppContext.BaseDirectory, "order-summary.rpt");
var document = Report.Open(input)
    .WithSavedData()
    .WithLocale(Locale.EnGb)
    .SavePdf("out.pdf");
Console.WriteLine($"Created {Path.GetFullPath("out.pdf")} ({document.Pages.Count} pages).");
