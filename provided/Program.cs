using System.Data;
using Reporter.Engine.Data;
using Reporter.Engine.Format;
using Reporter.Engine.Formula;
using Reporter.Engine.Layout;
using Reporter.Engine.Render;
using Reporter.Model;
using Reporter.Rpt;

string input = Path.Combine(AppContext.BaseDirectory, "order-summary.rpt");
ReportModel model = ReportModelBuilder.FromRpt(input);

using var rows = new DataTable("ORDERS");
rows.Columns.Add("ID", typeof(string));
rows.Columns.Add("CUSTOMER", typeof(string));
rows.Columns.Add("AMOUNT", typeof(decimal));
rows.Rows.Add("ORD-2001", "Provided Orchard", 123.45m);
rows.Rows.Add("ORD-2002", "Provided Workshop", 67.89m);

IReadOnlyDictionary<string, FormulaValue> parameters = ParameterBinding.Resolve(
    model, new Dictionary<string, string>(), useSavedValues: false);
model = ReportDataBinder.Bind(model, new DataTableRowSource(rows), parameters, input);

PaginatedDocument document = Paginator.Paginate(model, new PdfTextMeasurer(), Locale.EnGb, parameters);
PdfRenderer.RenderToFile(document, model, "out.pdf");
Console.WriteLine($"Created {Path.GetFullPath("out.pdf")} ({document.Pages.Count} pages).");
