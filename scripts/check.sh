#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
web_pid=
cleanup() {
  # Stop the web example and its app process so no server outlives the check.
  if [[ -n $web_pid ]]; then
    pkill -TERM -P "$web_pid" 2>/dev/null || true
    kill "$web_pid" 2>/dev/null || true
    wait "$web_pid" 2>/dev/null || true
  fi
  rm -rf -- "$work"
}
trap cleanup EXIT
mkdir "$work/saved" "$work/provided" "$work/datatable" "$work/excel" "$work/web" "$work/sqlite" "$work/fail"

# All projects restore the pinned public SDK and adapter packages.
dotnet restore "$root/FirstPdf.csproj"
dotnet restore "$root/provided/ProvidedPdf.csproj"
dotnet restore "$root/datatable/DataTablePdf.csproj"
dotnet restore "$root/excel/ExcelExport.csproj"
dotnet restore "$root/web/WebPdf.csproj"
dotnet restore "$root/database/DatabasePdf.csproj"
dotnet build "$root/database/DatabasePdf.csproj" --no-restore -warnaserror
dotnet build "$root/provided/ProvidedPdf.csproj" --no-restore -warnaserror
dotnet build "$root/datatable/DataTablePdf.csproj" --no-restore -warnaserror
dotnet build "$root/excel/ExcelExport.csproj" --no-restore -warnaserror
dotnet build "$root/web/WebPdf.csproj" --no-restore -warnaserror
dotnet build "$root/FirstPdf.csproj" --no-restore -warnaserror
(
  cd "$work/saved"
  dotnet run --project "$root/FirstPdf.csproj" --no-build --no-restore
)
(
  cd "$work/sqlite"
  dotnet run --project "$root/database/DatabasePdf.csproj" --no-build --no-restore -- sqlite-sample
)
(
  cd "$work/provided"
  dotnet run --project "$root/provided/ProvidedPdf.csproj" --no-build --no-restore
)
(
  cd "$work/datatable"
  dotnet run --project "$root/datatable/DataTablePdf.csproj" --no-build --no-restore
)
(
  cd "$work/excel"
  dotnet run --project "$root/excel/ExcelExport.csproj" --no-build --no-restore
)

for xlsx in "$work/excel/out.xlsx" "$work/excel/data.xlsx"; do
  test -s "$xlsx"
  test "$(head -c 2 "$xlsx")" = 'PK'
done
if command -v unzip >/dev/null 2>&1; then
  # The data workbook stores each order ID as an inline string in its worksheet XML.
  cells=$(unzip -p "$work/excel/data.xlsx" 'xl/worksheets/*.xml')
  for id in ORD-1001 ORD-1002 ORD-1003; do
    printf '%s\n' "$cells" | grep -Fq "$id"
  done
else
  echo "unzip not installed; checked Excel files, not cells."
fi

saved_pdfs=("$work/saved/out.pdf" "$work/sqlite/out.pdf")
web_example=""
if command -v curl >/dev/null 2>&1; then
  url="http://127.0.0.1:${REPORTER_WEB_PORT:-5199}"
  dotnet run --project "$root/web/WebPdf.csproj" --no-build --no-restore -- --urls "$url" \
    </dev/null >"$work/web/server.log" 2>&1 &
  web_pid=$!
  # Poll for about 30 seconds. Stop early if the server exits, for example on a busy port.
  # Fetch only after this server logs its bind, because another server on the port could answer.
  for _ in $(seq 60); do
    if ! kill -0 "$web_pid" 2>/dev/null; then
      break
    fi
    if grep -Fq "Now listening on: $url" "$work/web/server.log" &&
      curl -fs -o "$work/web/out.pdf" "$url/order-summary.pdf"; then
      break
    fi
    sleep 0.5
  done
  if ! kill -0 "$web_pid" 2>/dev/null || [[ ! -s "$work/web/out.pdf" ]]; then
    echo "The web example did not serve the PDF." >&2
    cat "$work/web/server.log" >&2
    exit 1
  fi
  saved_pdfs+=("$work/web/out.pdf")
  web_example=" web,"
else
  echo "curl not installed; skipped the web example run."
fi

for pdf in "${saved_pdfs[@]}"; do
  test -s "$pdf"
  test "$(head -c 5 "$pdf")" = '%PDF-'
  if command -v pdftotext >/dev/null 2>&1; then
    words=$(pdftotext -layout "$pdf" -)
    printf '%s\n' "$words" | grep -Eq 'ORD-1001.*Example Orchard.*125\.00'
    printf '%s\n' "$words" | grep -Eq 'ORD-1002.*Sample Workshop.*79\.50'
    printf '%s\n' "$words" | grep -Eq 'ORD-1003.*Demo Bakery.*240\.00'
    printf '%s\n' "$words" | grep -Eq 'TOTAL.*444\.50'
  fi
done
for pdf in "$work/provided/out.pdf" "$work/datatable/out.pdf"; do
  test -s "$pdf"
  test "$(head -c 5 "$pdf")" = '%PDF-'
  if command -v pdftotext >/dev/null 2>&1; then
    words=$(pdftotext -layout "$pdf" -)
    printf '%s\n' "$words" | grep -Eq 'ORD-2001.*Provided Orchard.*123\.45'
    printf '%s\n' "$words" | grep -Eq 'ORD-2002.*Provided Workshop.*67\.89'
    printf '%s\n' "$words" | grep -Eq 'TOTAL.*191\.34'
    if [[ $(printf '%s\n' "$words" | grep -Ec '^[[:space:]]*ORD-[[:digit:]]+([[:space:]]|$)') -ne 2 ]]; then
      echo "Expected exactly two order detail lines." >&2
      exit 1
    fi
    if printf '%s\n' "$words" | grep -Eq 'ORD-100[123]|444\.50'; then
      echo "An application-provided render replayed saved data." >&2
      exit 1
    fi
  fi
done
if ! command -v pdftotext >/dev/null 2>&1; then
  echo "pdftotext not installed; checked PDF files, not text."
fi

expect_failure() {
  local expected=$1
  shift
  if "$@" >"$work/failure.log" 2>&1; then
    echo "Expected the database example to fail." >&2
    exit 1
  fi
  if ! grep -Fq "$expected" "$work/failure.log"; then
    echo "The database example did not return the expected diagnostic." >&2
    exit 1
  fi
}

cd "$work/fail"
run=(dotnet run --project "$root/database/DatabasePdf.csproj" --no-build --no-restore --)
expect_failure 'Usage: DatabasePdf' "${run[@]}" unknown
for mode in postgres oracle sqlite sqlserver; do
  expect_failure 'Set REPORTER_DB_CONNECTION' env -u REPORTER_DB_CONNECTION "${run[@]}" "$mode"
done
# Construct a connection value for a nonexistent disposable test file. Do not print it.
missing="$work/missing.sqlite"
printf -v connection '%s=%s' 'Data Source' "$missing"
expect_failure 'Database render failed.' env REPORTER_DB_CONNECTION="$connection" "${run[@]}" sqlite
test ! -e "$missing"
test ! -e out.pdf
if grep -Fq "$missing" "$work/failure.log"; then
  echo "The error disclosed a connection detail." >&2
  exit 1
fi

# A client that continues after SQL errors must not insert into an existing table.
if command -v sqlite3 >/dev/null 2>&1; then
  existing="$work/existing.sqlite"
  sqlite3 -batch -init /dev/null "$existing" <<'SQL'
CREATE TABLE "ORDERS" AS
SELECT CAST('existing-order' AS TEXT) AS "ID",
       CAST('Existing test customer' AS TEXT) AS "CUSTOMER",
       CAST(1 AS NUMERIC) AS "AMOUNT";
SQL
  before=$(sqlite3 -batch -init /dev/null "$existing" 'SELECT * FROM "ORDERS" ORDER BY "ID";')
  if sqlite3 -batch -init /dev/null -cmd '.bail off' "$existing" < "$root/database/seed/sqlite.sql" >"$work/seed-error.log" 2>&1; then
    echo "The seed should reject an existing ORDERS table." >&2
    exit 1
  fi
  after=$(sqlite3 -batch -init /dev/null "$existing" 'SELECT * FROM "ORDERS" ORDER BY "ID";')
  if [[ "$before" != "$after" ]]; then
    echo "The seed changed an existing ORDERS table." >&2
    exit 1
  fi

  # A different value in a new disposable file proves the live query does not replay saved data.
  live="$work/live.sqlite"
  sqlite3 -batch -init /dev/null "$live" < "$root/database/seed/sqlite.sql"
  sqlite3 -batch -init /dev/null "$live" <<'SQL'
UPDATE "ORDERS" SET "CUSTOMER" = 'Marker Orchard', "AMOUNT" = 141.00 WHERE "ID" = 'ORD-1001';
SQL
  before=$(sqlite3 -batch -init /dev/null "$live" 'SELECT * FROM "ORDERS" ORDER BY "ID";')
  mkdir "$work/live"
  printf -v connection '%s=%s' 'Data Source' "$live"
  (
    cd "$work/live"
    env REPORTER_DB_CONNECTION="$connection" "${run[@]}" sqlite
  )
  after=$(sqlite3 -batch -init /dev/null "$live" 'SELECT * FROM "ORDERS" ORDER BY "ID";')
  test "$before" = "$after"
  pdf="$work/live/out.pdf"
  test -s "$pdf"
  test "$(head -c 5 "$pdf")" = '%PDF-'
  if command -v pdftotext >/dev/null 2>&1; then
    words=$(pdftotext -layout "$pdf" -)
    printf '%s\n' "$words" | grep -Eq 'ORD-1001.*Marker Orchard.*141\.00'
    printf '%s\n' "$words" | grep -Eq 'TOTAL.*460\.50'
    if printf '%s\n' "$words" | grep -Eq 'Example Orchard|125\.00'; then
      echo "The live render replayed a saved value." >&2
      exit 1
    fi
  fi
else
  echo "sqlite3 not installed; skipped the existing-table and live-file checks."
fi

echo "Saved-data, provided-data, DataTable, Excel,$web_example and SQLite examples passed. No external database server contacted."
