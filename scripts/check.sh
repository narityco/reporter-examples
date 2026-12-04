#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/saved" "$work/sqlite" "$work/fail"

# Both projects use the pinned public package and the matching provider DLLs.
dotnet restore "$root/FirstPdf.csproj"
dotnet restore "$root/database/DatabasePdf.csproj"
dotnet build "$root/database/DatabasePdf.csproj" --no-restore -warnaserror
dotnet build "$root/FirstPdf.csproj" --no-restore -warnaserror
(
  cd "$work/saved"
  dotnet run --project "$root/FirstPdf.csproj" --no-build --no-restore
)
(
  cd "$work/sqlite"
  dotnet run --project "$root/database/DatabasePdf.csproj" --no-build --no-restore -- sqlite-sample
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

echo "Saved-data and SQLite examples passed. No live database contacted."
