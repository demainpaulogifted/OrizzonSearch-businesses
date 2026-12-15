$ErrorActionPreference = 'Stop'
if (-not (Test-Path '.git')) { throw 'cd into the repo root first.' }
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Lit($path, $old, $new) {
  $p = Join-Path (Get-Location) $path; $c = [IO.File]::ReadAllText($p)
  if (-not $c.Contains($old)) { throw "Pattern not found in $path" }
  [IO.File]::WriteAllText($p, $c.Replace($old, $new), $utf8); Write-Host "patched $path"
}
function Splice($path, $pattern, $new) {
  $p = Join-Path (Get-Location) $path; $c = [IO.File]::ReadAllText($p)
  $m = [regex]::Match($c, $pattern)
  if (-not $m.Success) { throw "Regex not found in $path" }
  $c = $c.Substring(0, $m.Index) + $new + $c.Substring($m.Index + $m.Length)
  [IO.File]::WriteAllText($p, $c, $utf8); Write-Host "patched $path"
}

# Finish biz page (CRLF-aware)
Splice 'src/app/(public)/biz/[slug]/page.tsx' '\r?\nfunction buttonClasses\(variant: "primary" \| "outline", size: "sm", className\?: string\) \{[\s\S]*?\r?\n\}' ''
Splice 'src/app/(public)/biz/[slug]/page.tsx' '  const \{ pending \} = await searchParams;\r?\n' ''
Splice 'src/app/(public)/biz/[slug]/page.tsx' '  searchParams: Promise<\{ pending\?: string \}>;\r?\n' ''
Lit 'src/app/(public)/biz/[slug]/page.tsx' '  params, searchParams,' '  params,'

# Search
Lit 'src/lib/search/actions.ts' 'import { clampRadius } from "@/lib/geo";' 'import { clampRadius, haversineKm } from "@/lib/geo";'
Splice 'src/lib/search/actions.ts' '      const \{ haversineKm \} = require\("@/lib/geo"\);\r?\n' ''
Lit 'src/lib/search/actions.ts' 'reviews?: { rating: number }[];' 'reviews?: { rating: number; moderation_status?: string }[];'
Lit 'src/lib/search/actions.ts' 'const ratingRows = ((r as Row).reviews ?? []).filter((x) => typeof x.rating === "number");' 'const ratingRows = ((r as Row).reviews ?? []).filter((x) => typeof x.rating === "number" && x.moderation_status === "approved");'

# Admin review page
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

# Migration 18 apostrophe
Lit 'supabase/migrations/20261215000018_paid_business_submissions.sql' "('CI','Cote d'Ivoire','XOF','+225')," "('CI','Cote d''Ivoire','XOF','+225'),"

Write-Host 'Patches done. Running typecheck + build...'
if (-not (Test-Path 'node_modules')) { npm ci --no-audit --no-fund }
npm run typecheck
if ($LASTEXITCODE -ne 0) { throw 'TypeScript failed.' }
npm run build
if ($LASTEXITCODE -ne 0) { throw 'Build failed.' }
git add -A
git commit -m 'Fix submission wizard, admin allowlist auth, draft restore, preview, search'
git push -u origin fix/production-functionality
Write-Host 'DONE - pushed branch fix/production-functionality.'