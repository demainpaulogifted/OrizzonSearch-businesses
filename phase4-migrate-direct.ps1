# Direct migration script - bypasses CLI connection issues
param(
    [Parameter(Mandatory=$true)]
    [string]$SupabaseUrl,

    [Parameter(Mandatory=$true)]
    [string]$SupabaseServiceKey
)

Write-Host "Applying Phase 4 migrations directly via HTTP..." -ForegroundColor Cyan

$migrations = @(
    "20261215000011_advertising.sql",
    "20261215000012_payments.sql",
    "20261215000013_discounts.sql"
)

$successCount = 0
$failCount = 0

foreach ($migration in $migrations) {
    $migrationPath = Join-Path $PSScriptRoot "supabase\migrations\$migration"

    if (-not (Test-Path $migrationPath)) {
        Write-Host "âš  Migration file not found: $migration" -ForegroundColor Yellow
        $failCount++
        continue
    }

    Write-Host "`nApplying $migration..." -ForegroundColor Cyan
    $sql = Get-Content $migrationPath -Raw

    try {
        $body = @{
            query = $sql
        } | ConvertTo-Json -Depth 10

        $headers = @{
            "apikey" = $SupabaseServiceKey
            "Authorization" = "Bearer $SupabaseServiceKey"
            "Content-Type" = "application/json"
        }

        $response = Invoke-RestMethod -Uri "$SupabaseUrl/rest/v1/rpc/exec_sql" -Method POST -Body $body -Headers $headers

        if ($response) {
            Write-Host "âœ“ $migration applied successfully" -ForegroundColor Green
            $successCount++
        } else {
            Write-Host "âœ— $migration failed - no response" -ForegroundColor Red
            $failCount++
        }
    } catch {
        Write-Host "âœ— $migration failed: $($_.Exception.Message)" -ForegroundColor Red
        $failCount++
    }
}

Write-Host "`n================================" -ForegroundColor Cyan
Write-Host "Migration Summary:" -ForegroundColor Cyan
Write-Host "  Success: $successCount" -ForegroundColor Green
Write-Host "  Failed: $failCount" -ForegroundColor $(if ($failCount -gt 0) { "Red" } else { "Green" })
Write-Host "================================`n" -ForegroundColor Cyan

if ($failCount -gt 0) {
    Write-Host "Some migrations failed. Check Supabase Dashboard SQL Editor for details." -ForegroundColor Yellow
    Write-Host "You can manually run the SQL from: supabase\migrations\" -ForegroundColor Yellow
}

exit $failCount
