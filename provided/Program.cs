using System.Globalization;
using Reporter.Engine.Data;
using Reporter.Engine.Format;
using Reporter.Engine.Formula;
using Reporter.Engine.Layout;
using Reporter.Engine.Render;
using Reporter.Model;
using Reporter.Rpt;

string input = Path.Combine(AppContext.BaseDirectory, "order-summary.rpt");
ReportModel model = ReportModelBuilder.FromRpt(input);

var rows = new SavedRows(
    [
        new("ORDERS.ID", FieldValueType.String),
        new("ORDERS.CUSTOMER", FieldValueType.String),
        new("ORDERS.AMOUNT", FieldValueType.Number),
    ],
    [
        ["ORD-2001", "Provided Orchard", 123.45m.ToString(CultureInfo.InvariantCulture)],
        ["ORD-2002", "Provided Workshop", 67.89m.ToString(CultureInfo.InvariantCulture)],
    ]);

IReadOnlyDictionary<string, FormulaValue> parameters = ParameterBinding.Resolve(
    model, new Dictionary<string, string>(), useSavedValues: false);
model = ReportDataBinder.Bind(model, new ProvidedRowSource(rows), parameters, input);

PaginatedDocument document = Paginator.Paginate(model, new PdfTextMeasurer(), Locale.EnGb, parameters);
PdfRenderer.RenderToFile(document, model, "out.pdf");
Console.WriteLine($"Created {Path.GetFullPath("out.pdf")} ({document.Pages.Count} pages).");

sealed class ProvidedRowSource(SavedRows rows) : IRowSource
{
    public RowFetch Fetch(ReportModel report, IReadOnlyDictionary<string, FormulaValue> parameters)
        => new(rows, SelectionApplied: false);
}
