using Reporter.Engine.Data;
using Reporter.Engine.Format;
using Reporter.Engine.Formula;
using Reporter.Engine.Layout;
using Reporter.Engine.Render;
using Reporter.Model;
using Reporter.Rpt;

WebApplicationBuilder builder = WebApplication.CreateBuilder(args);
WebApplication app = builder.Build();

// Parse the .rpt once. Binding returns a new model, so the parsed one is never changed.
string input = Path.Combine(AppContext.BaseDirectory, "order-summary.rpt");
ReportModel report = ReportModelBuilder.FromRpt(input);

app.MapGet("/", () => "Open /order-summary.pdf to render the sample report.");

app.MapGet("/order-summary.pdf", () =>
{
    IReadOnlyDictionary<string, FormulaValue> parameters = ParameterBinding.Resolve(
        report, new Dictionary<string, string>(), useSavedValues: true);
    ReportModel bound = ReportDataBinder.Bind(report, new SavedDataRowSource(), parameters, input);
    PaginatedDocument document = Paginator.Paginate(bound, new PdfTextMeasurer(), Locale.EnGb, parameters);

    // Results.File disposes the stream after it sends the response.
    var pdf = new MemoryStream();
    PdfRenderer.Render(document, bound, pdf);
    pdf.Position = 0;
    return Results.File(pdf, "application/pdf", "order-summary.pdf");
});

app.Run();
