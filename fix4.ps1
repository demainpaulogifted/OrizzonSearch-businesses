$ErrorActionPreference = 'Stop'
if (-not (Test-Path '.git')) { throw 'cd into the repo root first.' }
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Lit($path, $old, $new) {
  $p = Join-Path (Get-Location) $path; $c = [IO.File]::ReadAllText($p)
  if (-not $c.Contains($old)) { throw "Pattern not found in $path" }
  [IO.File]::WriteAllText($p, $c.Replace($old, $new), $utf8); Write-Host "patched $path"
}
function Soft($path, $pattern, $new) {
  $p = Join-Path (Get-Location) $path; $c = [IO.File]::ReadAllText($p)
  $m = [regex]::Match($c, $pattern)
  if (-not $m.Success) { Write-Host "skipped (not present) $path"; return }
  $c = $c.Substring(0, $m.Index) + $new + $c.Substring($m.Index + $m.Length)
  [IO.File]::WriteAllText($p, $c, $utf8); Write-Host "patched $path"
}

# Optional cosmetic cleanup on biz page - skipped if not present
Soft 'src/app/(public)/biz/[slug]/page.tsx' '[ \t]*const \{ pending \} = await searchParams;\r?\n' ''

# Search: approved reviews only + remove require()
Lit 'src/lib/search/actions.ts' 'import { clampRadius } from "@/lib/geo";' 'import { clampRadius, haversineKm } from "@/lib/geo";'
Soft 'src/lib/search/actions.ts' '[ \t]*const \{ haversineKm \} = require\("@/lib/geo"\);\r?\n' ''
Lit 'src/lib/search/actions.ts' 'reviews?: { rating: number }[];' 'reviews?: { rating: number; moderation_status?: string }[];'
Lit 'src/lib/search/actions.ts' 'const ratingRows = ((r as Row).reviews ?? []).filter((x) => typeof x.rating === "number");' 'const ratingRows = ((r as Row).reviews ?? []).filter((x) => typeof x.rating === "number" && x.moderation_status === "approved");'

# Admin review page: service client after server guard
Lit 'src/app/(admin)/admin/businesses/page.tsx' "import { createClient } from '@/lib/supabase/server';" @'
import { requireAdmin } from '@/lib/auth/guards';
import { createAdminClient } from '@/lib/supabase/admin';
'@
Lit 'src/app/(admin)/admin/businesses/page.tsx' @'
export default async function AdminBusinessesPage() {
  const supabase = await createClient();
'@ @'
export default async function AdminBusinessesPage() {
  await requireAdmin();
  let supabase: any;
  try { supabase = createAdminClient(); }
  catch { return <div className="rounded-xl border border-red-200 bg-red-50 p-5 text-red-800">SUPABASE_SERVICE_ROLE_KEY is not configured on the server.</div>; }
'@

# Migration 18 apostrophe (fresh installs)
Lit 'supabase/migrations/20261215000018_paid_business_submissions.sql' "('CI','Cote d'Ivoire','XOF','+225')," "('CI','Cote d''Ivoire','XOF','+225'),"

Write-Host 'Patches done. Running typecheck + build...'
if (-not (Test-Path 'node_modules')) { npm ci --no-audit --no-fund }
npm run typecheck
if ($LASTEXITCODE -ne 0) { throw 'TypeScript failed - paste the errors above.' }
npm run build
if ($LASTEXITCODE -ne 0) { throw 'Build failed - paste the errors above.' }
git add -A
git commit -m 'Fix submission wizard, admin allowlist auth, draft restore, preview, search'
git push -u origin fix/production-functionality
Write-Host 'DONE - pushed branch fix/production-functionality.'