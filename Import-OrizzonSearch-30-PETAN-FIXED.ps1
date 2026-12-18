$ErrorActionPreference = "Stop"
$ProjectRef = "mzxoamlzvmbuieogowmh"
$MigrationName = "20261218153000_import_30_free_petan_directory"
$MigrationPath = "supabase/migrations/$MigrationName.sql"
$ProfilePath = "src/app/(public)/[slug]/page.tsx"

Write-Host "=== ORIZZONSEARCH: IMPORT 30 VERIFIED-SOURCE PETAN DIRECTORY RECORDS ===" -ForegroundColor Cyan
if (-not (Test-Path ".git")) { throw "Open the OrizzonSearch-businesses repository folder in VS Code first." }
$remote = (git remote get-url origin).Trim()
if ($remote -notmatch "demainpaulogifted/OrizzonSearch-businesses") { throw "Wrong repository remote: $remote" }
$branch = (git branch --show-current).Trim()
if ($branch -ne "main") { throw "You are on '$branch', not main. Switch to main first." }

# The previous script stopped at git diff --check. Clean up ONLY its two known partial edits.
$statusLines = @(git status --porcelain --untracked-files=all)
$allowedPaths = @($ProfilePath, $MigrationPath)
foreach ($line in $statusLines) {
  if ($line.Length -lt 4) { throw "Unexpected Git status entry: $line" }
  $changedPath = $line.Substring(3).Trim('"')
  if ($allowedPaths -notcontains $changedPath) { throw "Unrelated local change found ($changedPath). Nothing was overwritten; commit/stash it first." }
}
if ($statusLines.Count -gt 0) {
  if ($statusLines | Where-Object { $_.Substring(3).Trim('"') -eq $ProfilePath }) { git restore --source=HEAD -- $ProfilePath; if ($LASTEXITCODE -ne 0) { throw "Could not restore the partial profile edit." } }
  if (Test-Path -LiteralPath $MigrationPath) { Remove-Item -LiteralPath $MigrationPath -Force }
}

Write-Host "1/7 Updating main from GitHub..." -ForegroundColor Yellow
git fetch origin; if ($LASTEXITCODE -ne 0) { throw "git fetch failed." }
git pull --ff-only origin main; if ($LASTEXITCODE -ne 0) { throw "Could not fast-forward main." }
if ((git status --porcelain).Length -gt 0) { throw "Working tree is not clean after updating main." }

Write-Host "2/7 Writing migration from the exact supplied CSV data..." -ForegroundColor Yellow
New-Item -ItemType Directory -Force -Path "supabase/migrations" | Out-Null
if (Test-Path -LiteralPath $MigrationPath) { throw "Migration already exists; stopping to avoid overwriting it." }
$sql = @'
-- Free PETAN directory import. Data values are taken directly from the supplied CSV.
-- Re-runnable: existing business slugs are not overwritten; existing primary locations are preserved.
alter table public.businesses
  add column if not exists public_phones text[] not null default '{}',
  add column if not exists public_emails text[] not null default '{}',
  add column if not exists directory_source text,
  add column if not exists directory_source_url text,
  add column if not exists directory_data_status text,
  add column if not exists claim_status text not null default 'unclaimed',
  add column if not exists directory_payment_status text;

insert into public.business_categories (name, slug, icon, sort_order, is_active)
values ('Oil, Gas & Energy Services', 'oil-gas-energy-services', 'factory', 35, true)
on conflict (slug) do update set name=excluded.name, is_active=true;

create temporary table petan_source (
  name text, slug text, services text, address text, city text, state_region text,
  country_code text, website text, primary_phone text, phones text[], emails text[],
  source_name text, source_url text, data_status text, claim_status text, payment_status text
) on commit drop;

insert into petan_source values
  ('Accelerated Compact Energy Solutions Limited', 'accelerated-compact-energy-solutions-limited', 'Oilfield engineering and production services', '32 King Perekule Street, GRA Phase II, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.aces-ng.com', '+234 807 766 1250', array['+234 807 766 1250']::text[], array['chinyere.edoho@aces-ng.com', 'info@aces-ng.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Additional Oilfield Services Limited', 'additional-oilfield-services-limited', 'Slickline, well completion and wellhead maintenance', '97B Rumuogba Housing Estate, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.additionaloilfield.com', null, '{}'::text[], array['info@additionaloilfield.com', 'additionalof@yahoo.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Aftrac Limited', 'aftrac-limited', 'Well testing, sand management and early production facilities', '1 Nkpogu Road, Trans-Amadi Industrial Area, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.aftrac.com', '+234 803 307 0870', array['+234 803 307 0870', '+234 84 300 033']::text[], '{}'::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Alpha Integrated Energy Services Limited', 'alpha-integrated-energy-services-limited', 'Filtration, wellbore clean-up and solid-control services', 'Plot 305A Danjuma Drive, Trans-Amadi Industrial Layout, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.alphanigeria.com', '+234 805 319 9992', array['+234 805 319 9992']::text[], array['info@alphanigeria.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('ANA Industries Limited', 'ana-industries-limited', 'Drilling-fluid chemicals and drilling-fluid engineering', 'Plot 375 High Street, off Ordinance Road, Trans-Amadi, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.anaindustriesLimited.com', '+234 84 465 831', array['+234 84 465 831', '+234 84 489 529']::text[], array['ana@anaindustriesLimited.net']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Ansett Integrated Services Limited', 'ansett-integrated-services-limited', 'Coring, petrophysical laboratory and reservoir-fluid services', '68 Ordinance Road, Trans-Amadi, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.ansettgroup.com', '+234 84 461 138', array['+234 84 461 138', '+234 84 462 532', '+234 803 708 2625']::text[], array['edith.akwaeke@ansettgroup.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('A-Plus Resources Limited', 'a-plus-resources-limited', 'Fire and gas detection, safety equipment and engineering', '67 Emekuku Street, Suite 16, D-Line, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.aplusresources.com', '+234 808 057 6976', array['+234 808 057 6976', '+234 709 875 0782']::text[], array['tony.okoroafor@aplusresources.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Atlantic Bluewater Services Limited', 'atlantic-bluewater-services-limited', 'Engineering, fabrication, corrosion control and pipeline repair', 'Km 14, East-West/Uniport Road, Rumosi-Akpor, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.atlanticbluewater.com', '+234 805 709 9966', array['+234 805 709 9966']::text[], '{}'::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Ashbard Energy Company Limited', 'ashbard-energy-company-limited', 'Well services, valve maintenance, NDT and instrumentation', '18A Chief Nwuke Street, Trans-Amadi Industrial Layout, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.ashbardenergy.com', '+234 803 674 2534', array['+234 803 674 2534', '+234 908 143 8222', '+234 908 140 2333']::text[], array['info@ashbardenergy.com', 'businessdevelopment@ashbardenergy.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Atlantic Fluids & Integrated Services Limited', 'atlantic-fluids-integrated-services-limited', 'Drilling fluids, mud engineering and filtration services', '19 Jessy & Jenny Street, Trans-Amadi Industrial Layout, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.atlanticfluids.com', '+234 848 966 51', array['+234 848 966 51', '+234 805 360 3136', '+234 803 305 7150', '+234 803 312 6390', '+234 803 444 40913']::text[], array['admin@atlanticfluids.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Benkline Nigeria Limited', 'benkline-nigeria-limited', 'Asset integrity, equipment maintenance and logistics support', '4 Mina Close, Evo Road, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.benklineLimited.com', '+234 815 266 5083', array['+234 815 266 5083']::text[], array['John-onwan@benklineLimited.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('B.G. Technical Limited', 'b-g-technical-limited', 'Pipeline and well services, pigging and pipeline integrity', '141/149 Trans-Amadi Industrial Layout, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.bgtechnical.com', '+234 903 900 0029', array['+234 903 900 0029', '+234 803 548 0023', '+234 803 548 0015']::text[], array['geoff.o@bgtechnical.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Catobi Nigeria Enterprise Limited', 'catobi-nigeria-enterprise-limited', 'Valve procurement, maintenance, installation and testing', '25/27 Nembe Street, Rumuibekwe, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.catobi.com', '+234 84 303 067', array['+234 84 303 067']::text[], array['info@catobi.com', 'support@catobi.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Ce-Stalong Resources Limited', 'ce-stalong-resources-limited', 'Fabrication, flowline installation and industrial maintenance', '12/14 Ekwu Okah Avenue, off Eleme-Onne Road, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.ce-stalong.com', '+234 805 542 636', array['+234 805 542 636']::text[], array['info@ce-stalong.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Chairborne Global Services Limited', 'chairborne-global-services-limited', 'Installation, commissioning, security and technical manpower', '55/57 Apara Road, off Evo Road, GRA Phase II, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.chairbornegsl.com', '+234 906 243 6650', array['+234 906 243 6650', '+234 906 243 6651']::text[], array['info@chairbornegsl.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Charkin Maritime and Offshore Safety Limited', 'charkin-maritime-and-offshore-safety-limited', 'Offshore safety, maritime and OPITO training', 'Km 4 East-West Road, after Jephtah College, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.charkinggroup.com', '+234 803 310 4647', array['+234 803 310 4647']::text[], array['charles.wami@charkinggroup.com', 'safetytraining@charkinggroup.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Chesroc Nigeria Limited', 'chesroc-nigeria-limited', 'Oil and gas engineering, platform operations and maintenance', 'Plot 236 Iyowuna Drive, off Peter Odili Road, Trans-Amadi Industrial Layout, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.chesroc.com', '+234 84 797 683', array['+234 84 797 683']::text[], array['kodusami@chesroc.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Ciscon Services Limited', 'ciscon-services-limited', 'Casing, tubing, fishing tools and well-completion services', 'Km 14, Aba/Port Harcourt Expressway, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.cisconservices.com', '+234 84 612 081', array['+234 84 612 081', '+234 84 612 082', '+234 84 612 288', '+234 84 612 023', '+234 84 612 273']::text[], array['shawley.coker@cisconservices.com', 'boni.akpan@cisconservices.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('De-Coon Services Limited', 'de-coon-services-limited', 'Marine logistics, dredging, engineering and fabrication', 'Plot 11, Dr Peter Odili Road, Trans-Amadi Industrial Layout, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.de-coon.com', '+234 803 342 2880', array['+234 803 342 2880', '+234 807 129 0664']::text[], array['operations@de-coon.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Dover Engineering Limited', 'dover-engineering-limited', 'Engineering design, project management and procurement support', 'Louis House, 350 Aba Road, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.doverengineering.com', '+234 84 463 693', array['+234 84 463 693', '+234 84 463 694', '+234 1 262 4159']::text[], array['elokaejeh@doverengineering.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Drillpet International Limited', 'drillpet-international-limited', 'Drilling, directional drilling and specialty mud-loss solutions', '46 Ordinance Road, off Trans-Amadi Industrial Layout, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.hobarkintl.com', '+234 84 464 823', array['+234 84 464 823']::text[], array['obi_okoroafor@hobarkintl.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Drillog Petro-dynamics Limited', 'drillog-petro-dynamics-limited', 'Drilling control, LWD/MWD and directional drilling', 'Plot C 104, Trans-Amadi Industrial Layout, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.drillogpdl.com', '+234 704 308 3746', array['+234 704 308 3746']::text[], array['drillogp@drillogpdl.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('DSV Pipetronix Limited', 'dsv-pipetronix-limited', 'Pipeline integrity assessment and pipeline services', '1 Rumuibekwe Road, Rumuibekwe Housing Estate, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.dsvpipetronixng.com', '+234 84 767 548', array['+234 84 767 548', '+234 815 359 2251']::text[], array['enquiries@dsvpipetronixng.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('DTN Integrated Services', 'dtn-integrated-services', 'Pipeline integrity, logistics, procurement and fabrication', '179 Dr Frank Eke Road, Woji, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.dtnintegrated.com', '+234 816 544 2575', array['+234 816 544 2575']::text[], array['support@dtnintegratedservices.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Elshcon Nigeria Limited', 'elshcon-nigeria-limited', 'Oil and gas construction, marine logistics and engineering', 'Deborah Lawson House, F6, Abacha Road, GRA Phase III, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.elshcon.com', null, '{}'::text[], '{}'::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Eunisell Limited', 'eunisell-limited', 'Industrial chemicals, lubricants and oilfield products', 'Plot 49/51 Danjuma Drive, Trans-Amadi Industrial Layout, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.eunisell.com', '+234 908 765 9940', array['+234 908 765 9940']::text[], array['info@eunisell.com', 'sales@eunisell.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Fairtex Nigeria Limited', 'fairtex-nigeria-limited', 'Procurement, offshore construction, inspection and marine support', 'No. 1 Fairtex Avenue, Ekwọu-Apa Okwurunwen, off Port Harcourt-Aba Expressway, Elelenwo, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.fairtex.com.ng', '+234 809 954 2111', array['+234 809 954 2111', '+234 809 781 4524', '+234 806 822 3540']::text[], array['info@fairtex.com.ng', 'fairtex@fairtex.com.ng']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Flosmart Energy Services Limited', 'flosmart-energy-services-limited', 'Well testing, gauges, recorders and corrosion monitoring', 'Plot 88 Rivoc Road, Trans-Amadi Industrial Layout, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.flosmart.com', '+234 803 492 2242', array['+234 803 492 2242']::text[], array['info@flosmart.com', 'omoregbee@flosmart.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('Felpet (Nig.) Limited', 'felpet-nig-limited', 'Engineering supplies, valves, fittings and structural steel', '43 Apara Road, Port Harcourt, Rivers State, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.felpet.com', '+234 802 224 9999', array['+234 802 224 9999']::text[], array['felpetsales@aol.com', 'felpetsales@felpet.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested'),
  ('First Marine & Engineering Services Limited', 'first-marine-engineering-services-limited', 'Drilling, dredging, construction and marine logistics', 'Km 184 Airport Road, beside Winners Chapel, Eliogbolo, Port Harcourt, Nigeria', 'Port Harcourt', 'Rivers State', 'NG', 'https://www.firstmarineeng.com', '+234 803 859 6175', array['+234 803 859 6175']::text[], array['info@firstmarineeng.com', 'reena@firstmarineeng.com']::text[], 'PETAN membership directory (2024 edition; hosted Jan 2026)', 'https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf', 'Needs reconfirmation with business before publication', 'Not Yet Claimed', 'No payment requested');

insert into public.businesses (
  owner_id, name, slug, description, tagline, meta_description, category_id,
  primary_phone, website, public_phones, public_emails,
  directory_source, directory_source_url, directory_data_status,
  claim_status, directory_payment_status, submission_status,
  moderation_status, verification_status, publication_status
)
select
  'c4f47df2-3f5f-4170-8165-791fcccad235'::uuid,
  s.name, s.slug, s.services, left(s.services, 120), left(s.services, 160), c.id,
  s.primary_phone, nullif(s.website,''), s.phones, s.emails,
  s.source_name, s.source_url, s.data_status,
  'unclaimed', s.payment_status, 'completed',
  'approved', 'unverified', 'published'
from petan_source s
cross join (select id from public.business_categories where slug='oil-gas-energy-services' limit 1) c
on conflict (slug) do nothing;

insert into public.business_locations (
  business_id, name, slug, address_line1, city, state_region, country_code,
  is_primary, moderation_status, verification_status, publication_status
)
select b.id, b.name, s.slug || '-primary-location', s.address, s.city,
  s.state_region, s.country_code, true, 'approved', 'unverified', 'published'
from petan_source s
join public.businesses b on b.slug=s.slug
where not exists (
  select 1 from public.business_locations l where l.business_id=b.id and l.is_primary=true
);
'@
Set-Content -LiteralPath $MigrationPath -Value $sql -Encoding utf8

Write-Host "3/7 Updating public business profile contact display..." -ForegroundColor Yellow
$profile = Get-Content -Raw -LiteralPath $ProfilePath
$oldSelect = 'id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website,'
$newSelect = 'id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website, public_phones, public_emails, directory_source, directory_source_url, directory_data_status, claim_status,'
if (-not $profile.Contains($oldSelect)) { throw "Expected profile query not found; stopping." }
$profile = $profile.Replace($oldSelect, $newSelect)
$profile = $profile.Replace('  let b = published;', '  let b: any = published;')
$oldPhone = '{b.primary_phone && (<a href={`tel:${b.primary_phone}`} className="flex items-center gap-2 text-navy-700 hover:text-brand-700"><Phone className="size-4 text-primary-600" /> {b.primary_phone}</a>)}'
$newContact = @'
{b.primary_phone && (<a href={`tel:${b.primary_phone}`} className="flex items-center gap-2 text-navy-700 hover:text-brand-700"><Phone className="size-4 text-primary-600" /> {b.primary_phone}</a>)}
              {Array.isArray(b.public_phones) && b.public_phones.filter((phone: string) => phone && phone !== b.primary_phone).map((phone: string) => (<a key={phone} href={`tel:${phone}`} className="flex items-center gap-2 text-navy-700 hover:text-brand-700"><Phone className="size-4 text-primary-600" /> {phone}</a>))}
              {Array.isArray(b.public_emails) && b.public_emails.map((email: string) => (<a key={email} href={`mailto:${email}`} className="flex items-center gap-2 break-all text-navy-700 hover:text-brand-700"><span className="text-primary-600">✉</span> {email}</a>))}
'@
if (-not $profile.Contains($oldPhone)) { throw "Expected contact phone display not found; stopping." }
$profile = $profile.Replace($oldPhone, $newContact.TrimEnd())
$disclosure = @'
          {b.directory_source && (
            <p className="mt-3 rounded-lg bg-soft p-3 text-xs leading-5 text-navy-600">
              Directory source: {b.directory_source}. This listing is unclaimed and not independently verified. Contact details may need reconfirmation with the business.
              {b.directory_source_url && <> <a href={b.directory_source_url} target="_blank" rel="noopener noreferrer" className="font-semibold text-primary-700 underline">View source</a>.</>}
            </p>
          )}
'@
$mobileContact = @'
          <section className="lg:hidden rounded-xl border border-line bg-white p-4">
            <h2 className="mb-3 text-sm font-extrabold text-navy-900">Contact</h2>
            <div className="space-y-2 text-sm">
              {b.primary_phone && (<a href={`tel:${b.primary_phone}`} className="flex items-center gap-2 text-navy-700"><Phone className="size-4 text-primary-600" /> {b.primary_phone}</a>)}
              {Array.isArray(b.public_phones) && b.public_phones.filter((phone: string) => phone && phone !== b.primary_phone).map((phone: string) => (<a key={phone} href={`tel:${phone}`} className="flex items-center gap-2 text-navy-700"><Phone className="size-4 text-primary-600" /> {phone}</a>))}
              {Array.isArray(b.public_emails) && b.public_emails.map((email: string) => (<a key={email} href={`mailto:${email}`} className="flex items-center gap-2 break-all text-navy-700"><span className="text-primary-600">✉</span> {email}</a>))}
              {b.website && (<a href={b.website} target="_blank" rel="noopener noreferrer" className="flex items-center gap-2 text-navy-700"><Globe className="size-4 text-primary-600" /> {new URL(b.website).host}</a>)}
            </div>
            {b.directory_source && (<p className="mt-3 rounded-lg bg-soft p-3 text-xs leading-5 text-navy-600">Directory source: {b.directory_source}. This listing is unclaimed and not independently verified. Contact details may need reconfirmation. {b.directory_source_url && <a href={b.directory_source_url} target="_blank" rel="noopener noreferrer" className="font-semibold text-primary-700 underline">View source</a>}</p>)}
          </section>
'@
$mobileAnchor = '          {galleryImages.length > 0 && ('
if (-not $profile.Contains($mobileAnchor)) { throw "Expected mobile contact insertion point not found; stopping." }
$profile = $profile.Replace($mobileAnchor, $mobileContact + "`r`n" + $mobileAnchor)
$anchor = '            {social.length > 0 && ('
if (-not $profile.Contains($anchor)) { throw "Expected source disclosure insertion point not found; stopping." }
$profile = $profile.Replace($anchor, $disclosure + "`r`n" + $anchor)
$profile = $profile.TrimEnd() + "`r`n"
[System.IO.File]::WriteAllText($ProfilePath, $profile, [System.Text.UTF8Encoding]::new($false))

Write-Host "4/7 Checking patch and dependencies..." -ForegroundColor Yellow
git diff --check; if ($LASTEXITCODE -ne 0) { throw "git diff --check failed. No database migration was applied." }
if (-not (Test-Path "node_modules")) { npm ci; if ($LASTEXITCODE -ne 0) { throw "npm ci failed." } }

Write-Host "5/7 Running TypeScript and production build..." -ForegroundColor Yellow
npm run typecheck; if ($LASTEXITCODE -ne 0) { throw "TypeScript failed. No database migration was applied." }
npm run build; if ($LASTEXITCODE -ne 0) { throw "Production build failed. No database migration was applied." }

Write-Host "6/7 Applying migration to Supabase project $ProjectRef..." -ForegroundColor Yellow
npx supabase --version; if ($LASTEXITCODE -ne 0) { throw "Supabase CLI unavailable. Install it, then rerun." }
npx supabase link --project-ref $ProjectRef; if ($LASTEXITCODE -ne 0) { throw "Supabase link failed; migration not applied." }
npx supabase db push --linked --yes; if ($LASTEXITCODE -ne 0) { throw "Supabase migration failed. Review the CLI output before retrying." }

Write-Host "7/7 Committing and pushing to GitHub main..." -ForegroundColor Yellow
git add $MigrationPath $ProfilePath
git commit -m "Import 30 free PETAN business directory listings"; if ($LASTEXITCODE -ne 0) { throw "Git commit failed." }
git push origin main; if ($LASTEXITCODE -ne 0) { throw "Git push failed. Commit is local; resolve GitHub authentication and run git push origin main." }
Write-Host "SUCCESS: migration applied, PETAN records imported, profile contacts updated, build passed, and main pushed." -ForegroundColor Green
Write-Host "All records assigned to paulotubo30@gmail.com; no payment records or Google review counts created. Listings remain unclaimed and unverified." -ForegroundColor Green
