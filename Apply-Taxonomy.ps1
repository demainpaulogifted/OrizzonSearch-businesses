# Apply-Taxonomy.ps1
$ErrorActionPreference = "Stop"
if (-not (Test-Path "package.json")) { throw "Run from repo root." }
function Write-Utf8([string]$p, [string]$c) {
  $d = Split-Path -Parent $p
  if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
  [System.IO.File]::WriteAllText($p, $c, [System.Text.UTF8Encoding]::new($false))
  Write-Host "  wrote $p" -ForegroundColor Green
}
$LF = "`n"

# ---------- migration + seed ----------
$sql = @'
-- ============ TAXONOMY: subcategories + service presets ============
create table if not exists public.business_subcategories (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references public.business_categories(id) on delete cascade,
  name text not null,
  slug text not null unique,
  match_terms text[] not null default '{}',
  sort_order int not null default 0
);
create table if not exists public.business_subcategory_map (
  business_id uuid not null references public.businesses(id) on delete cascade,
  subcategory_id uuid not null references public.business_subcategories(id) on delete cascade,
  primary key (business_id, subcategory_id)
);
create table if not exists public.service_presets (
  id uuid primary key default gen_random_uuid(),
  subcategory_id uuid not null references public.business_subcategories(id) on delete cascade,
  name text not null,
  slug text not null unique
);
alter table public.business_subcategories enable row level security;
alter table public.service_presets enable row level security;
alter table public.business_subcategory_map enable row level security;
drop policy if exists "subcats_read" on public.business_subcategories;
create policy "subcats_read" on public.business_subcategories for select using (true);
drop policy if exists "presets_read" on public.service_presets;
create policy "presets_read" on public.service_presets for select using (true);
drop policy if exists "submap_read" on public.business_subcategory_map;
create policy "submap_read" on public.business_subcategory_map for select using (true);
drop policy if exists "submap_owner_write" on public.business_subcategory_map;
create policy "submap_owner_write" on public.business_subcategory_map for all to authenticated
  using (business_id in (select id from public.businesses where owner_id = auth.uid()))
  with check (business_id in (select id from public.businesses where owner_id = auth.uid()));

-- ---- subcategories for every category ----
insert into public.business_subcategories (category_id, name, slug, match_terms, sort_order)
select c.id, v.name, v.slug, v.terms, v.ord
from public.business_categories c
join (values
  ('shopping-retail','Fashion & Clothing','shop-fashion',array['%fashion%','%cloth%','%apparel%'],1),
  ('shopping-retail','Electronics & Gadgets','shop-electronics',array['%electron%','%gadget%','%phone%'],2),
  ('shopping-retail','Beauty & Personal Care','shop-beauty',array['%beauty%','%cosmet%','%skincare%'],3),
  ('shopping-retail','Home & Living','shop-home-living',array['%home%','%furniture%','%decor%'],4),
  ('shopping-retail','Groceries & Foodstuff','shop-groceries',array['%grocer%','%food%'],5),
  ('shopping-retail','Kids & Babies','shop-kids',array['%kid%','%bab%'],6),
  ('shopping-retail','Sports & Outdoors','shop-sports',array['%sport%','%outdoor%'],7),
  ('shopping-retail','Arts & Crafts','shop-arts-crafts',array['%art%','%craft%'],8),
  ('oil-gas-energy-services','Drilling & Well Services','oil-drilling',array['%drill%','%well%'],1),
  ('oil-gas-energy-services','Marine & Offshore Support','oil-marine',array['%marine%','%offshore%','%vessel%'],2),
  ('oil-gas-energy-services','Oilfield & Industrial Chemicals','oil-chemicals',array['%chemical%','%fluid%'],3),
  ('oil-gas-energy-services','Pipeline & Asset Integrity','oil-pipeline',array['%pipeline%','%integrity%','%ndt%','%inspection%'],4),
  ('oil-gas-energy-services','Electrical & Instrumentation','oil-electrical',array['%electrical%','%instrument%','%control%'],5),
  ('oil-gas-energy-services','Maintenance & Rotating Equipment','oil-maintenance',array['%maintenance%','%rotating%','%repair%'],6),
  ('oil-gas-energy-services','Procurement & Supply Chain','oil-procurement',array['%procurement%','%supply%'],7),
  ('oil-gas-energy-services','Environmental & Laboratory','oil-environmental',array['%environment%','%laborator%','%lab%'],8),
  ('oil-gas-energy-services','Logistics & Heavy Lift','oil-logistics',array['%logistic%','%transport%','%lifting%','%haul%'],9),
  ('oil-gas-energy-services','Safety & Training','oil-safety',array['%safety%','%training%'],10),
  ('restaurants-food','Local Cuisine','food-local',array['%local%'],1),
  ('restaurants-food','Fast Food & Grills','food-fast',array['%fast%','%grill%'],2),
  ('restaurants-food','Catering & Events','food-catering',array['%cater%'],3),
  ('health-wellness','Clinics & General Practice','health-clinic',array['%clinic%'],1),
  ('health-wellness','Pharmacy & Medicines','health-pharmacy',array['%pharm%'],2),
  ('health-wellness','Fitness & Therapy','health-fitness',array['%fitness%','%therapy%'],3),
  ('real-estate','Sales & Lettings','estate-sales',array['%sale%','%let%'],1),
  ('real-estate','Property Management','estate-management',array['%manag%'],2),
  ('real-estate','Development & Construction','estate-development',array['%develop%'],3),
  ('technology-it','Web & Software Development','tech-web',array['%web%','%software%'],1),
  ('technology-it','IT Support & Networking','tech-support',array['%support%','%network%'],2),
  ('technology-it','Digital Marketing & SEO','tech-marketing',array['%marketing%','%seo%'],3),
  ('education-training','Schools & Colleges','edu-schools',array['%school%'],1),
  ('education-training','Vocational & Skills','edu-vocational',array['%vocational%','%skill%'],2),
  ('education-training','Tutoring & Exam Prep','edu-tutoring',array['%tutor%'],3),
  ('automotive','Repairs & Servicing','auto-repairs',array['%repair%','%servic%'],1),
  ('automotive','Spare Parts & Accessories','auto-parts',array['%part%'],2),
  ('automotive','Car Sales & Rentals','auto-sales',array['%sale%','%rent%'],3),
  ('business-services','Consulting & Advisory','biz-consulting',array['%consult%'],1),
  ('business-services','Accounting & Tax','biz-accounting',array['%account%','%tax%'],2),
  ('business-services','HR & Recruitment','biz-hr',array['%hr%','%recruit%'],3),
  ('travel-tourism','Tours & Excursions','travel-tours',array['%tour%'],1),
  ('travel-tourism','Ticketing & Visas','travel-ticketing',array['%ticket%','%visa%'],2),
  ('beauty-personal-care','Hair & Nail Care','beauty-hair',array['%hair%','%nail%'],1),
  ('beauty-personal-care','Spa & Massage','beauty-spa',array['%spa%','%massage%'],2),
  ('fashion-clothing','Menswear','fashion-men',array['%men%'],1),
  ('fashion-clothing','Womenswear','fashion-women',array['%women%'],2),
  ('fashion-clothing','Tailoring & Bespoke','fashion-tailoring',array['%tailor%'],3),
  ('home-furniture','Living & Bedroom','home-living-bedroom',array['%bedroom%','%living%'],1),
  ('home-furniture','Kitchen & Dining','home-kitchen',array['%kitchen%','%dining%'],2),
  ('electronics-gadgets','Phones & Tablets','elec-phones',array['%phone%','%tablet%'],1),
  ('electronics-gadgets','Computing & Accessories','elec-computing',array['%comput%','%laptop%'],2),
  ('media-publishing','Printing & Publishing','media-print',array['%print%','%publish%'],1),
  ('media-publishing','Photography & Video','media-photo',array['%photo%','%video%'],2),
  ('arts-entertainment','Events & Shows','arts-events',array['%event%','%show%'],1),
  ('arts-entertainment','Music & Performance','arts-music',array['%music%'],2),
  ('sports-fitness','Gyms & Training','sports-gyms',array['%gym%'],1),
  ('sports-fitness','Clubs & Leagues','sports-clubs',array['%club%'],2),
  ('agriculture-farming','Crop Production','agro-crops',array['%crop%'],1),
  ('agriculture-farming','Livestock & Poultry','agro-livestock',array['%livestock%','%poultry%'],2),
  ('agriculture-farming','Agro Processing','agro-processing',array['%process%'],3),
  ('construction-building','Civil & Structural','construct-civil',array['%civil%','%structural%'],1),
  ('construction-building','Finishing & Interiors','construct-finishing',array['%finish%','%interior%'],2),
  ('legal-services','Corporate & Commercial','legal-corporate',array['%corporate%'],1),
  ('legal-services','Litigation & Disputes','legal-litigation',array['%litig%'],2),
  ('finance-insurance','Banking & Lending','finance-lending',array['%lend%','%bank%'],1),
  ('finance-insurance','Insurance & Risk','finance-insurance-risk',array['%insur%'],2),
  ('logistics-delivery','Courier & Last Mile','logistics-courier',array['%courier%','%delivery%'],1),
  ('logistics-delivery','Freight & Warehousing','logistics-freight',array['%freight%','%warehous%'],2),
  ('hotels-lodging','Hotels & Resorts','hotels-resorts',array['%hotel%','%resort%'],1),
  ('hotels-lodging','Short Lets & Apartments','hotels-shortlet',array['%short%','%apartment%'],2),
  ('events-occasions','Planning & Coordination','events-planning',array['%plan%'],1),
  ('events-occasions','Decor & Rentals','events-decor',array['%decor%','%rental%'],2),
  ('photography-videography','Portrait & Studio','photo-studio',array['%studio%','%portrait%'],1),
  ('photography-videography','Event Coverage','photo-event',array['%event%'],2),
  ('cleaning-services','Home & Office Cleaning','clean-home-office',array['%home%','%office%'],1),
  ('cleaning-services','Industrial & Post-Construction','clean-industrial',array['%industrial%'],2),
  ('religious-organizations','Churches','rel-churches',array['%church%'],1),
  ('religious-organizations','Mosques','rel-mosques',array['%mosque%'],2),
  ('non-profit-ngo','Humanitarian & Relief','ngo-relief',array['%relief%'],1),
  ('non-profit-ngo','Community Development','ngo-community',array['%community%'],2),
  ('government-public-services','Agencies & Parastatals','gov-agencies',array['%agenc%'],1),
  ('government-public-services','Citizen Services','gov-citizen',array['%citizen%'],2),
  ('pet-services','Veterinary Care','pet-vet',array['%vet%'],1),
  ('pet-services','Grooming & Boarding','pet-grooming',array['%groom%','%board%'],2),
  ('beauty-salons-spas','Full-Service Salons','salons-full',array['%salon%'],1),
  ('beauty-salons-spas','Day Spas','salons-day',array['%spa%'],2),
  ('bars-nightlife','Bars & Lounges','bars-lounges',array['%bar%','%lounge%'],1),
  ('bars-nightlife','Clubs & Nightlife','bars-clubs',array['%club%'],2),
  ('cafes-bakeries','Coffee & Tea','cafe-coffee',array['%coffee%','%tea%'],1),
  ('cafes-bakeries','Bakery & Pastries','cafe-bakery',array['%bak%','%pastr%'],2),
  ('pharmacies','Retail Pharmacy','pharm-retail',array['%retail%'],1),
  ('pharmacies','Compounding & Advisory','pharm-compounding',array['%compound%'],2),
  ('hospitals-clinics','General Hospitals','hosp-general',array['%general%'],1),
  ('hospitals-clinics','Specialist Clinics','hosp-specialist',array['%special%'],2)
) as v(cat_slug, name, slug, terms, ord) on c.slug = v.cat_slug
on conflict (slug) do nothing;

-- ---- service presets for the two live categories ----
insert into public.service_presets (subcategory_id, name, slug)
select s.id, p.name, p.slug
from public.business_subcategories s
join (values
  ('shop-fashion','Ready-to-wear fashion','svc-fashion-ready'),
  ('shop-fashion','Ankara & traditional wear','svc-fashion-ankara'),
  ('shop-fashion','Shoes & accessories','svc-fashion-shoes'),
  ('shop-electronics','Phones & tablets','svc-elec-phones'),
  ('shop-electronics','Laptops & computing','svc-elec-laptops'),
  ('shop-electronics','Home appliances','svc-elec-appliances'),
  ('shop-beauty','Skincare & cosmetics','svc-beauty-skincare'),
  ('shop-beauty','Hair care products','svc-beauty-hair'),
  ('shop-beauty','Fragrances','svc-beauty-fragrance'),
  ('shop-home-living','Furniture','svc-home-furniture'),
  ('shop-home-living','Home decor','svc-home-decor'),
  ('shop-home-living','Kitchen & household','svc-home-kitchen'),
  ('shop-groceries','Foodstuff & groceries','svc-groc-food'),
  ('shop-kids','Kids clothing & toys','svc-kids-clothing'),
  ('shop-sports','Sportswear & gear','svc-sports-gear'),
  ('shop-arts-crafts','Handmade crafts & art','svc-arts-handmade'),
  ('oil-drilling','Drilling support services','svc-oil-drilling-support'),
  ('oil-drilling','Well testing & intervention','svc-oil-well-testing'),
  ('oil-marine','Offshore vessel support','svc-oil-vessel'),
  ('oil-marine','Marine logistics & crewing','svc-oil-marine-logistics'),
  ('oil-chemicals','Production & drilling chemicals','svc-oil-prod-chemicals'),
  ('oil-chemicals','Chemical blending & supply','svc-oil-blending'),
  ('oil-chemicals','Water treatment solutions','svc-oil-water'),
  ('oil-pipeline','Pipeline construction & management','svc-oil-pipeline-mgmt'),
  ('oil-pipeline','Inspection & NDT','svc-oil-ndt'),
  ('oil-pipeline','Asset integrity management','svc-oil-integrity'),
  ('oil-electrical','Electrical & instrumentation','svc-oil-electrical'),
  ('oil-electrical','Control systems & automation','svc-oil-controls'),
  ('oil-maintenance','General maintenance','svc-oil-maintenance'),
  ('oil-maintenance','Rotating equipment repair','svc-oil-rotating'),
  ('oil-procurement','Global procurement','svc-oil-procurement'),
  ('oil-procurement','Supply chain & distribution','svc-oil-supply'),
  ('oil-environmental','Environmental & laboratory support','svc-oil-environmental'),
  ('oil-environmental','Fluid condition monitoring','svc-oil-monitoring'),
  ('oil-logistics','Heavy lifting & transportation','svc-oil-heavy-lift'),
  ('oil-logistics','Haulage & warehousing','svc-oil-haulage'),
  ('oil-safety','Offshore safety & survival training','svc-oil-safety-training'),
  ('oil-safety','HSE consulting','svc-oil-hse')
) as p(sub_slug, name, slug) on s.slug = p.sub_slug
on conflict (slug) do nothing;

-- ---- auto-link PETAN + any business whose services match subcategory terms ----
insert into public.business_subcategory_map (business_id, subcategory_id)
select b.id, s.id
from public.businesses b
join public.business_subcategories s on s.category_id = b.category_id
where exists (
  select 1 from unnest(b.services) sv
  where sv ilike any(s.match_terms)
)
on conflict do nothing;

-- ---- OrizzonCart: subcategories + services ----
insert into public.business_subcategory_map (business_id, subcategory_id)
select b.id, s.id
from public.businesses b
join public.business_subcategories s on s.slug in ('shop-fashion','shop-electronics','shop-beauty','shop-home-living','shop-groceries')
where b.slug = 'orizzoncart-marketplace'
on conflict do nothing;

update public.businesses set services = array[
  'Ready-to-wear fashion','Ankara & traditional wear','Phones & tablets','Laptops & computing',
  'Skincare & cosmetics','Hair care products','Furniture','Home decor','Kitchen & household',
  'Foodstuff & groceries','Flash deals','Verified storefronts'
]
where slug = 'orizzoncart-marketplace' and (services is null or cardinality(services) = 0);
'@
Write-Utf8 "supabase/migrations/20261224_taxonomy.sql" $sql

# ---------- profile: subcategory chips ----------
$chips = @'
import { createClient } from "@/lib/supabase/server";

export async function SubcategoryChips({ businessId }: { businessId: string }) {
  const supabase = await createClient();
  const { data, error } = await supabase
    .from("business_subcategory_map")
    .select("subcategory:business_subcategories(name,slug)")
    .eq("business_id", businessId);
  if (error || !data || !data.length) return null;
  const names = (data as any[]).map((r) => r.subcategory?.name).filter(Boolean);
  if (!names.length) return null;
  return (
    <section aria-label="Specialities">
      <h2 className="mb-2 text-sm font-extrabold text-navy-900">Specialities</h2>
      <div className="flex flex-wrap gap-1.5">
        {names.map((n: string) => (
          <span key={n} className="rounded-full border border-primary-600/25 bg-primary-50 px-2.5 py-1 text-xs font-semibold text-primary-700">{n}</span>
        ))}
      </div>
    </section>
  );
}

export async function getSubcategoryNames(businessId: string): Promise<string[]> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .from("business_subcategory_map")
    .select("subcategory:business_subcategories(name)")
    .eq("business_id", businessId);
  if (error || !data) return [];
  return (data as any[]).map((r) => r.subcategory?.name).filter(Boolean);
}
'@
Write-Utf8 "src/components/profile/subcategory-chips.tsx" $chips

# ---------- owner picker: /dashboard/taxonomy ----------
$taxPage = @'
import Link from "next/link";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { Card, buttonClasses, SectionHeader } from "@/components/ui";
import { saveTaxonomy } from "./actions";

export default async function TaxonomyPage({ searchParams }: { searchParams: Promise<{ b?: string; saved?: string }> }) {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=/dashboard/taxonomy");
  const sp = await searchParams;
  const supabase = await createClient();
  const { data: biz } = await supabase.from("businesses").select("id,name,slug,category_id,services,category:business_categories(name)").eq("owner_id", user.id);
  const businesses = (biz ?? []) as any[];
  if (!businesses.length) return (
    <div className="mx-auto max-w-3xl px-4 py-8"><SectionHeader title="Subcategories & Services" /><Card className="p-6 text-sm text-navy-600">Add a business first.</Card></div>
  );
  const active = businesses.find((b) => b.id === sp.b) ?? businesses[0];
  const { data: subs } = await supabase.from("business_subcategories").select("id,name,slug").eq("category_id", active.category_id).order("sort_order");
  const subcats = (subs ?? []) as any[];
  const { data: links } = await supabase.from("business_subcategory_map").select("subcategory_id").eq("business_id", active.id);
  const linked = new Set(((links ?? []) as any[]).map((l) => l.subcategory_id));
  const { data: presets } = await supabase.from("service_presets").select("id,name,subcategory_id").in("subcategory_id", subcats.map((s) => s.id));
  const presetList = (presets ?? []) as any[];
  const currentServices: string[] = Array.isArray(active.services) ? active.services : [];

  return (
    <div className="mx-auto max-w-3xl px-4 py-8">
      <SectionHeader title="Subcategories & Services" subtitle="Choose what this business offers. Shown on its public profile." />
      {sp.saved && <Card className="mb-4 border-emerald-200 bg-emerald-50 p-3 text-sm text-emerald-800">Saved.</Card>}
      <div className="mb-4 flex flex-wrap gap-2">
        {businesses.map((b) => (
          <Link key={b.id} href={`/dashboard/taxonomy?b=${b.id}`} className={buttonClasses(b.id === active.id ? "primary" : "outline", "sm")}>{b.name}</Link>
        ))}
      </div>
      <Card className="p-5">
        <form action={saveTaxonomy} className="space-y-6">
          <input type="hidden" name="business_id" value={active.id} />
          <div>
            <p className="mb-2 text-sm font-extrabold text-navy-900">Subcategories ({active.category?.name})</p>
            <div className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
              {subcats.map((s) => (
                <label key={s.id} className="flex items-center gap-2 text-sm text-navy-700">
                  <input type="checkbox" name="subcats" value={s.id} defaultChecked={linked.has(s.id)} /> {s.name}
                </label>
              ))}
            </div>
          </div>
          <div>
            <p className="mb-2 text-sm font-extrabold text-navy-900">Services</p>
            <div className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
              {presetList.map((p) => (
                <label key={p.id} className="flex items-center gap-2 text-sm text-navy-700">
                  <input type="checkbox" name="services" value={p.name} defaultChecked={currentServices.includes(p.name)} /> {p.name}
                </label>
              ))}
            </div>
            <p className="mt-3 mb-1 text-xs font-bold text-navy-900">Custom services (one per line)</p>
            <textarea name="custom" rows={4} className="w-full rounded-lg border border-line px-3 py-2 text-sm"
              defaultValue={currentServices.filter((s) => !presetList.some((p) => p.name === s)).join("\n")} />
          </div>
          <button type="submit" className={buttonClasses("primary", "md")}>Save subcategories & services</button>
        </form>
      </Card>
    </div>
  );
}
'@
Write-Utf8 "src/app/(dashboard)/dashboard/taxonomy/page.tsx" $taxPage

$taxAction = @'
"use server";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";

export async function saveTaxonomy(formData: FormData) {
  const user = await getCurrentUser();
  if (!user) redirect("/login");
  const businessId = String(formData.get("business_id") ?? "");
  const supabase = await createClient();
  const { data: b } = await supabase.from("businesses").select("id,slug,owner_id").eq("id", businessId).maybeSingle();
  if (!b || b.owner_id !== user.id) redirect("/dashboard/taxonomy");

  const subcats = formData.getAll("subcats").map(String);
  const presetServices = formData.getAll("services").map(String);
  const custom = String(formData.get("custom") ?? "").split("\n").map((s) => s.trim()).filter(Boolean);
  const services = Array.from(new Set([...presetServices, ...custom]));

  await supabase.from("business_subcategory_map").delete().eq("business_id", businessId);
  if (subcats.length) {
    await supabase.from("business_subcategory_map").insert(subcats.map((s) => ({ business_id: businessId, subcategory_id: s })));
  }
  await supabase.from("businesses").update({ services }).eq("id", businessId);

  revalidatePath(`/${b.slug}`);
  revalidatePath("/dashboard/taxonomy");
  redirect(`/dashboard/taxonomy?b=${businessId}&saved=1`);
}
'@
Write-Utf8 "src/app/(dashboard)/dashboard/taxonomy/actions.ts" $taxAction

# ---------- patch profile page ----------
$p = "src/app/(public)/[slug]/page.tsx"
$c = [System.IO.File]::ReadAllText($p).Replace("`r`n", "`n")
if ($c.Contains("SubcategoryChips")) {
  Write-Host "  page.tsx already patched" -ForegroundColor Yellow
} else {
  $imp = 'import { LocationsBlock } from "@/components/profile/locations-block";'
  $c = $c.Replace($imp, $imp + $LF + 'import { SubcategoryChips, getSubcategoryNames } from "@/components/profile/subcategory-chips";')
  $anchor = '  const highlights: string[] = Array.isArray((extras as any)?.highlights) ? (extras as any).highlights : [];'
  $c = $c.Replace($anchor, $anchor + $LF + '  const subcatNames = await getSubcategoryNames(b.id);')
  $glance = '          <AtAGlance foundedYear={foundedYear} highlights={highlights} />'
  $c = $c.Replace($glance, '          <SubcategoryChips businessId={b.id} />' + $LF + $glance)
  $kw = '    keywords, sameAs: social.map((s: any) => s.url),'
  $c = $c.Replace($kw, '    keywords: [...keywords, ...subcatNames], sameAs: social.map((s: any) => s.url),')
  Write-Utf8 $p $c
}

Write-Host "`nDONE. Run supabase/migrations/20261224_taxonomy.sql in Supabase, then:" -ForegroundColor Cyan
Write-Host "  npx tsc --noEmit ; npm run build"
Write-Host "  git add -A ; git commit -m 'feat(taxonomy): subcategories + service presets + owner picker' ; git push origin main"