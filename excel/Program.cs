using Reporter.Engine.Data;
using Reporter.Engine.Export;
using Reporter.Engine.Format;
using Reporter.Engine.Formula;
using Reporter.Engine.Layout;
using Reporter.Engine.Render;
using Reporter.Model;
using Reporter.Rpt;

string input = Path.Combine(AppContext.BaseDirectory, "order-summary.rpt");
ReportModel model = ReportModelBuilder.FromRpt(input);

IReadOnlyDictionary<string, FormulaValue> parameters = ParameterBinding.Resolve(
    model, new Dictionary<string, string>(), useSavedValues: true);
model = ReportDataBinder.Bind(model, new SavedDataRowSource(), parameters, input);

PaginatedDocument document = Paginator.Paginate(model, new PdfTextMeasurer(), Locale.EnGb, parameters);

// out.xlsx keeps the page layout. data.xlsx holds the bound rows as a plain table for analysis.
ExcelExportResult pages = ExcelExporter.ExportDocumentToFile(document, model, "out.xlsx");
ExcelExportResult data = ExcelExporter.ExportDataToFile(model, "data.xlsx");
foreach (ExcelExportWarning warning in pages.Warnings.Concat(data.Warnings))
{
    Console.WriteLine($"{warning.Code}: {warning.Message}");
}
Console.WriteLine($"Created {Path.GetFullPath("out.xlsx")} ({pages.Sheets} sheets of pages).");
Console.WriteLine($"Created {Path.GetFullPath("data.xlsx")} ({data.Rows} data rows).");
