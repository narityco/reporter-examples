#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/saved" "$work/provided" "$work/datatable" "$work/sqlite" "$work/fail"

# All projects restore the pinned public SDK and adapter packages.
dotnet restore "$root/FirstPdf.csproj"
dotnet restore "$root/provided/ProvidedPdf.csproj"
dotnet restore "$root/datatable/DataTablePdf.csproj"
dotnet restore "$root/database/DatabasePdf.csproj"
dotnet build "$root/database/DatabasePdf.csproj" --no-restore -warnaserror
dotnet build "$root/provided/ProvidedPdf.csproj" --no-restore -warnaserror
dotnet build "$root/datatable/DataTablePdf.csproj" --no-restore -warnaserror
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

for pdf in "$work/saved/out.pdf" "$work/sqlite/out.pdf"; do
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

echo "Saved-data, provided-data, DataTable, and SQLite examples passed. No external database server contacted."
