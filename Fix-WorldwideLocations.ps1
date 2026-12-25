# Fix-WorldwideLocations.ps1 - repairs actions.ts, upgrades seed script, removes nested duplicate
$ErrorActionPreference = "Continue"
$PSNativeCommandUseErrorActionPreference = $false
$root = (Get-Location).Path

if (!(Test-Path -LiteralPath (Join-Path $root "package.json"))) {
  Write-Host "ERROR: run from the repo root." -ForegroundColor Red; exit 1
}

function Norm([string]$s) { return $s -replace "`r`n", "`n" }
function Read-Repo([string]$rel) { return [System.IO.File]::ReadAllText((Join-Path $root $rel)) }
function Save-Repo([string]$rel, [string]$content) {
  $full = Join-Path $root $rel
  $dir = Split-Path $full -Parent
  if (!(Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [System.IO.File]::WriteAllText($full, $content, [System.Text.UTF8Encoding]::new($false))
}
function Patch-Text([string]$rel, [string]$old, [string]$new, [string]$label) {
  $c = Read-Repo $rel; $old = Norm $old; $new = Norm $new
  if ($c.Contains($new)) { Write-Host "  already: $label" -ForegroundColor DarkGray; return }
  if (!$c.Contains($old)) { Write-Host "  WARNING anchor missing: $label" -ForegroundColor Yellow; return }
  Save-Repo $rel ($c.Replace($old, $new)); Write-Host "  patched  $label" -ForegroundColor Green
}
function Patch-Through([string]$rel, [string]$start, [string]$end, [string]$new, [string]$label) {
  $c = Read-Repo $rel; $new = Norm $new
  $i = $c.IndexOf($start)
  if ($i -lt 0) { Write-Host "  WARNING start missing: $label" -ForegroundColor Yellow; return }
  $j = $c.IndexOf($end, $i + $start.Length)
  if ($j -lt 0) { Write-Host "  WARNING end missing: $label" -ForegroundColor Yellow; return }
  Save-Repo $rel ($c.Substring(0, $i) + $new + $c.Substring($j + $end.Length))
  Write-Host "  patched  $label" -ForegroundColor Green
}

Write-Host "== 1/4 Restore actions.ts from git ==" -ForegroundColor Cyan
git checkout -- src/lib/business/actions.ts
$act = "src/lib/business/actions.ts"
$c = Read-Repo $act
if (!$c.Contains("checkSlugAvailability")) {
  Write-Host "ERROR: restored file still lacks checkSlugAvailability. Stop and paste this output back." -ForegroundColor Red
  exit 1
}
Write-Host "  restored OK (all original exports back)" -ForegroundColor Green

Write-Host "== 2/4 Re-apply the 3 intended edits with safe anchors ==" -ForegroundColor Cyan

Patch-Through $act "const locationSchema = z.object({" "`n});" @'
const optionalCoord = (min: number, max: number) =>
  z.preprocess((v) => (v === "" || v == null ? undefined : v), z.coerce.number().min(min).max(max).optional());

const locationSchema = z.object({
  locationName: z.string().trim().min(2, "Location name is required.").max(120),
  countryCode: z.string().trim().length(2, "Choose the business country.").transform((v) => v.toUpperCase()),
  stateRegion: z.string().trim().max(80).optional().or(z.literal("")),
  city: z.string().trim().min(1, "City is required.").max(80),
  district: z.string().trim().max(120).optional().or(z.literal("")),
  addressLine1: z.string().trim().max(200).optional().or(z.literal("")),
  addressLine2: z.string().trim().max(200).optional().or(z.literal("")),
  postalCode: z.string().trim().max(20).optional().or(z.literal("")),
  latitude: optionalCoord(-90, 90),
  longitude: optionalCoord(-180, 180),
  formattedAddress: z.string().trim().max(500).optional().or(z.literal("")),
  placeId: z.string().trim().max(200).optional().or(z.literal("")),
  locationSource: z.enum(["manual", "osm", "google", "device", "import"]).default("manual"),
  locationAccuracy: z.enum(["rooftop", "building", "street", "locality", "approximate"]).optional().or(z.literal("")),
}).superRefine((v, ctx) => {
  if ((v.latitude == null) !== (v.longitude == null)) {
    ctx.addIssue({ code: "custom", path: ["latitude"], message: "Provide both latitude and longitude, or leave both empty." });
  }
});
'@ "locationSchema (safe slice)"

Patch-Text $act @'
      latitude: "Latitude", longitude: "Longitude",
'@ @'
      latitude: "Latitude", longitude: "Longitude",
      district: "District", addressLine2: "Address line 2",
      formattedAddress: "Formatted address", placeId: "Place ID",
      locationSource: "Location source", locationAccuracy: "Location accuracy",
'@ "labels"

Patch-Through $act "const { data: loc, error: locErr } = await supabase" ".single();" @'
const { data: loc, error: locErr } = await supabase
    .from("business_locations")
    .insert({
      business_id: biz.id,
      name: step2.data.locationName,
      slug: `${step1.data.slug}-${slugify(step2.data.locationName || step2.data.city || "main")}`,
      country_code: step2.data.countryCode || null,
      state_region: step2.data.stateRegion || null,
      city: step2.data.city || null,
      district: step2.data.district || null,
      address_line1: step2.data.addressLine1 || null,
      address_line2: step2.data.addressLine2 || null,
      postal_code: step2.data.postalCode || null,
      latitude: step2.data.latitude ?? null,
      longitude: step2.data.longitude ?? null,
      formatted_address: step2.data.formattedAddress || null,
      place_id: step2.data.placeId || null,
      location_source: step2.data.locationSource,
      location_accuracy: step2.data.locationAccuracy || null,
      is_primary: true,
      moderation_status: "pending_review",
      verification_status: "unverified",
      publication_status: "unpublished",
    })
    .select("id")
    .single();
'@ "location insert"

Write-Host "== 3/4 Upgrade seed script (adds --sql mode, robust env reading) ==" -ForegroundColor Cyan
$seed = @'
// Usage:
//   node scripts/seed-world-countries.mjs --sql   -> writes supabase/seed-world-countries.sql (paste into SQL Editor)
//   node scripts/seed-world-countries.mjs         -> upserts via API (needs service key in .env.local)
import { readFileSync, writeFileSync } from "node:fs";
import { createClient } from "@supabase/supabase-js";

const SQL_MODE = process.argv.includes("--sql");

function readEnvFile(path) {
  try {
    const buf = readFileSync(path);
    let txt;
    if (buf[0] === 0xff && buf[1] === 0xfe) txt = buf.toString("utf16le");
    else txt = buf.toString("utf8");
    txt = txt.replace(/^\uFEFF/, "");
    const env = {};
    for (const line of txt.split(/\r?\n/)) {
      const m = line.match(/^\s*([A-Za-z0-9_]+)\s*=\s*(.*)\s*$/);
      if (m) env[m[1]] = m[2].replace(/^["']|["']$/g, "").trim();
    }
    return env;
  } catch { return {}; }
}

const ZERO_DEC = new Set(["BIF","CLP","DJF","GNF","ISK","JPY","KMF","KRW","PYG","RWF","UGX","VND","VUV","XAF","XOF","XPF"]);
const THREE_DEC = new Set(["BHD","IQD","JOD","KWD","LYD","OMR","TND"]);

const res = await fetch("https://raw.githubusercontent.com/mledoze/countries/master/countries.json");
if (!res.ok) { console.error("Dataset download failed:", res.status); process.exit(1); }
const countries = await res.json();

const currencies = new Map();
const rows = [];
for (const c of countries) {
  if (!c.cca2) continue;
  const codes = Object.keys(c.currencies ?? {});
  for (const code of codes) {
    if (!currencies.has(code)) {
      const meta = c.currencies[code];
      currencies.set(code, {
        code, name: meta?.name || code, symbol: meta?.symbol || code,
        decimals: ZERO_DEC.has(code) ? 0 : THREE_DEC.has(code) ? 3 : 2,
      });
    }
  }
  const phone = c.idd?.root ? `${c.idd.root}${(c.idd.suffixes ?? [""])[0] ?? ""}` : null;
  rows.push({
    code: c.cca2,
    name: c.name?.common ?? c.cca2,
    currency_code: codes[0] ?? "USD",
    phone_code: phone && phone.length <= 8 ? phone : (c.idd?.root ?? null),
    center_lat: c.latlng?.[0] ?? null,
    center_lng: c.latlng?.[1] ?? null,
  });
}
if (!currencies.has("USD")) currencies.set("USD", { code: "USD", name: "US Dollar", symbol: "$", decimals: 2 });

if (SQL_MODE) {
  const esc = (s) => String(s).replace(/'/g, "''");
  const curVals = [...currencies.values()]
    .map((c) => `('${esc(c.code)}','${esc(c.name)}','${esc(c.symbol)}',${c.decimals})`).join(",\n  ");
  const countryVals = rows
    .map((r) => `('${r.code}','${esc(r.name)}','${r.currency_code}',${r.phone_code ? `'${esc(r.phone_code)}'` : "null"},${r.center_lat ?? "null"},${r.center_lng ?? "null"},false,true)`)
    .join(",\n  ");
  const centroidVals = rows.filter((r) => r.center_lat != null)
    .map((r) => `('${r.code}',${r.center_lat},${r.center_lng})`).join(",\n  ");
  const sql = `-- Generated by scripts/seed-world-countries.mjs --sql
-- Run AFTER 20261225000001_worldwide_locations.sql

insert into public.currencies (code,name,symbol,decimals) values
  ${curVals}
on conflict (code) do nothing;

insert into public.countries (code,name,currency_code,phone_code,center_lat,center_lng,business_plans_enabled,is_active) values
  ${countryVals}
on conflict (code) do nothing;

update public.countries c set center_lat = v.lat, center_lng = v.lng
from (values
  ${centroidVals}
) as v(code,lat,lng)
where c.code = v.code;
`;
  writeFileSync("supabase/seed-world-countries.sql", sql, "utf8");
  console.log("Wrote supabase/seed-world-countries.sql");
  console.log("Next: Supabase Dashboard -> SQL Editor -> New query -> paste that file -> Run.");
  process.exit(0);
}

const env = { ...readEnvFile(".env"), ...readEnvFile(".env.local"), ...process.env };
const url = env.NEXT_PUBLIC_SUPABASE_URL;
const key = env.SUPABASE_SERVICE_ROLE_KEY || env.SUPABASE_SECRET_KEY;
if (!url || !key) {
  console.error("Missing NEXT_PUBLIC_SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY in .env.local");
  console.error("Alternative: run  node scripts/seed-world-countries.mjs --sql  and paste the generated SQL into the Supabase SQL Editor.");
  process.exit(1);
}

const supabase = createClient(url, key, { auth: { persistSession: false } });
const apiRows = rows.map((r) => ({ ...r, business_plans_enabled: false, is_active: true }));

let r = await supabase.from("currencies").upsert([...currencies.values()], { onConflict: "code", ignoreDuplicates: true });
if (r.error) { console.error("currencies:", r.error.message); process.exit(1); }
r = await supabase.from("countries").upsert(apiRows, { onConflict: "code", ignoreDuplicates: true });
if (r.error) { console.error("countries:", r.error.message); process.exit(1); }
r = await supabase.from("countries").upsert(
  rows.map(({ code, center_lat, center_lng }) => ({ code, center_lat, center_lng })),
  { onConflict: "code" }
);
if (r.error) { console.error("centroids:", r.error.message); process.exit(1); }

const { count } = await supabase.from("countries").select("*", { count: "exact", head: true });
console.log(`Done. countries table now has ${count} rows.`);
'@
Save-Repo "scripts/seed-world-countries.mjs" (Norm $seed)
Write-Host "  seed script upgraded" -ForegroundColor Green

Write-Host "== 4/4 Move nested duplicate folder out of the repo ==" -ForegroundColor Cyan
$nested = Join-Path $root "OrizzonSearch-businesses"
if (Test-Path -LiteralPath $nested) {
  $dest = Join-Path (Split-Path $root -Parent) "OrizzonSearch-businesses-nested-copy"
  if (Test-Path -LiteralPath $dest) {
    Write-Host "  WARNING: $dest already exists - move the nested folder manually." -ForegroundColor Yellow
  } else {
    Move-Item -LiteralPath $nested -Destination $dest
    Write-Host "  moved nested copy to $dest" -ForegroundColor Green
  }
} else {
  Write-Host "  no nested duplicate found" -ForegroundColor DarkGray
}

Write-Host "== Verify ==" -ForegroundColor Cyan
npm run typecheck
npm run build
Write-Host ""
Write-Host "If typecheck and build pass, do the database step in the SQL Editor (see chat)." -ForegroundColor Cyan