$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
function Save-File {
  param([string]$rel, [string]$content)
  $path = Join-Path $root $rel
  $dir = Split-Path $path -Parent
  if (!(Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "fixed $rel"
}

Save-File "supabase/migrations/20261215000007_customer_engagement.sql" @'
create table public.saved_businesses (
  user_id uuid not null references public.profiles(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  saved_at timestamptz not null default now(),
  primary key (user_id, business_id)
);
create table public.business_follows (
  user_id uuid not null references public.profiles(id) on delete cascade,
  business_id uuid not null references public.businesses(id) on delete cascade,
  followed_at timestamptz not null default now(),
  primary key (user_id, business_id)
);
create type public.review_moderation_status as enum ('pending_review','approved','rejected','hidden');
create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  rating int not null check (rating between 1 and 5),
  title text, body text not null,
  moderation_status public.review_moderation_status not null default 'pending_review',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger reviews_updated_at before update on public.reviews
  for each row execute function public.set_updated_at();
create index reviews_business_idx on public.reviews(business_id, created_at desc);
create table public.profile_views (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  visitor_hash text, country text, state_region text, city text, referrer text,
  event_type text not null check (event_type in ('view','call_click','website_click','direction_click')),
  created_at timestamptz not null default now()
);
create index profile_views_business_idx on public.profile_views(business_id, created_at desc);
create or replace view public.business_daily_stats as
select business_id, (created_at at time zone 'UTC')::date as day, event_type, country, count(*)::int as count
from public.profile_views
where public.owns_business(business_id) or public.is_admin()
group by 1,2,3,4;
grant select on public.business_daily_stats to authenticated;
alter table public.saved_businesses enable row level security;
alter table public.business_follows enable row level security;
alter table public.reviews enable row level security;
alter table public.profile_views enable row level security;
create policy "saved_own" on public.saved_businesses for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "follows_own" on public.business_follows for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "reviews_public_read" on public.reviews for select to anon, authenticated using (moderation_status = 'approved');
create policy "reviews_insert_own" on public.reviews for insert to authenticated with check (
  author_id = auth.uid() and exists (select 1 from public.businesses b where b.id = business_id and b.publication_status = 'published' and b.moderation_status = 'approved'));
create policy "reviews_update_own" on public.reviews for update to authenticated using (author_id = auth.uid()) with check (author_id = auth.uid());
create policy "reviews_delete_own_or_admin" on public.reviews for delete to authenticated using (author_id = auth.uid() or public.is_admin());
create policy "views_insert" on public.profile_views for insert to anon, authenticated with check (true);
'@

Save-File "supabase/migrations/20261215000010_search_rpc.sql" @'
create or replace function public.search_businesses(
  p_q text default null, p_category uuid default null, p_country text default null,
  p_location text default null, p_lat double precision default null, p_lng double precision default null,
  p_radius int default null, p_verified boolean default false, p_open boolean default false,
  p_limit int default 12, p_offset int default 0
)
returns table (
  id uuid, name text, slug text, tagline text, logo_url text, cover_image_url text,
  category_name text, verification_status text, city text, country text,
  latitude double precision, longitude double precision, distance_km double precision,
  rating numeric, review_count int, total_count bigint
)
language sql stable security invoker set search_path = ''
as $$
  select b.id, b.name, b.slug, b.tagline, b.logo_url, b.cover_image_url,
    bc.name, b.verification_status::text, bl.city, bl.country_code, bl.latitude, bl.longitude,
    case when p_lat is not null and p_lng is not null and bl.latitude is not null and bl.longitude is not null then
      6371 * acos(least(1.0, cos(radians(p_lat))*cos(radians(bl.latitude))*cos(radians(bl.longitude)-radians(p_lng)) + sin(radians(p_lat))*sin(radians(bl.latitude))))
    end,
    coalesce(rv.avg_rating,0)::numeric(3,1), coalesce(rv.cnt,0)::int, count(*) over()
  from public.businesses b
  join public.business_locations bl on bl.business_id = b.id and bl.is_primary
    and bl.publication_status = 'published' and bl.moderation_status = 'approved'
  left join public.business_categories bc on bc.id = b.category_id
  left join lateral (
    select avg(r.rating) avg_rating, count(*) cnt from public.reviews r
    where r.business_id = b.id and r.moderation_status = 'approved'
  ) rv on true
  where b.publication_status = 'published' and b.moderation_status = 'approved'
    and (p_q is null or b.search_vector @@ plainto_tsquery('english', p_q))
    and (p_category is null or b.category_id = p_category)
    and (p_country is null or bl.country_code = p_country)
    and (p_location is null or bl.city ilike '%'||p_location||'%' or bl.state_region ilike '%'||p_location||'%' or b.name ilike '%'||p_location||'%')
    and (not p_verified or b.verification_status = 'verified')
    and (not p_open or exists (
      select 1 from public.operating_hours h where h.business_id = b.id
        and h.weekday = extract(dow from (now() at time zone 'UTC')) and not h.is_closed
        and h.opens_at <= (now() at time zone 'UTC')::time and h.closes_at >= (now() at time zone 'UTC')::time))
    and (p_lat is null or p_lng is null or p_radius is null or (
      bl.latitude is not null and bl.longitude is not null and
      6371 * acos(least(1.0, cos(radians(p_lat))*cos(radians(bl.latitude))*cos(radians(bl.longitude)-radians(p_lng)) + sin(radians(p_lat))*sin(radians(bl.latitude)))) <= p_radius))
  order by 13 asc nulls last, (b.verification_status = 'verified') desc, coalesce(rv.avg_rating,0) desc
  limit greatest(1, least(p_limit, 50)) offset greatest(0, p_offset)
$$;
grant execute on function public.search_businesses(text,uuid,text,text,double precision,double precision,int,boolean,boolean,int,int) to anon, authenticated;
'@

Save-File "src/lib/search/actions.ts" @'
"use server";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { clampRadius } from "@/lib/geo";

const searchSchema = z.object({
  q: z.string().trim().max(120).optional(),
  categoryId: z.string().uuid().optional(),
  location: z.string().trim().max(80).optional(),
  country: z.string().length(2).optional(),
  nearMeLat: z.coerce.number().min(-90).max(90).optional(),
  nearMeLng: z.coerce.number().min(-180).max(180).optional(),
  radiusKm: z.coerce.number().optional(),
  verifiedOnly: z.coerce.boolean().optional(),
  openNow: z.coerce.boolean().optional(),
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(50).default(12),
});
export type SearchInput = z.infer<typeof searchSchema>;
export type SearchResult = {
  id: string; name: string; slug: string; tagline: string | null;
  logoUrl: string | null; coverImageUrl: string | null; categoryName: string | null;
  verificationStatus: string; city: string | null; country: string | null;
  latitude: number | null; longitude: number | null; distanceKm: number | null;
  rating: number; reviewCount: number;
};
export type SearchOutput = { items: SearchResult[]; total: number; page: number; pageSize: number; input: SearchInput };

export async function searchBusinesses(raw: unknown): Promise<SearchOutput> {
  const parsed = searchSchema.safeParse(raw);
  const input: SearchInput = parsed.success ? parsed.data : { page: 1, pageSize: 12 };
  const hasNearMe = typeof input.nearMeLat === "number" && typeof input.nearMeLng === "number";
  const radius = hasNearMe ? clampRadius(input.radiusKm) : null;
  const offset = (input.page - 1) * input.pageSize;
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("search_businesses", {
    p_q: input.q || null, p_category: input.categoryId || null, p_country: input.country || null,
    p_location: input.location || null, p_lat: hasNearMe ? input.nearMeLat! : null,
    p_lng: hasNearMe ? input.nearMeLng! : null, p_radius: radius,
    p_verified: !!input.verifiedOnly, p_open: !!input.openNow,
    p_limit: input.pageSize, p_offset: offset,
  });
  if (error) {
    console.warn("[search] rpc failed:", error.message);
    return { items: [], total: 0, page: input.page, pageSize: input.pageSize, input };
  }
  const rows = (data ?? []) as any[];
  const items: SearchResult[] = rows.map((r) => ({
    id: r.id, name: r.name, slug: r.slug, tagline: r.tagline, logoUrl: r.logo_url,
    coverImageUrl: r.cover_image_url, categoryName: r.category_name, verificationStatus: r.verification_status,
    city: r.city, country: r.country, latitude: r.latitude, longitude: r.longitude,
    distanceKm: r.distance_km != null ? Math.round(r.distance_km * 10) / 10 : null,
    rating: Number(r.rating) || 0, reviewCount: r.review_count ?? 0,
  }));
  return { items, total: rows[0]?.total_count ?? items.length, page: input.page, pageSize: input.pageSize, input };
}
'@

Save-File "src/lib/business/actions.ts" @'
"use server";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { uploadBusinessMedia } from "@/lib/storage";
import { isValidSlug, slugify } from "@/lib/slug";
import type { ActionState } from "@/lib/validation";

const basicSchema = z.object({
  name: z.string().trim().min(2, "Business name is required.").max(120),
  categoryId: z.string().uuid("Select a category."),
  phone: z.string().trim().max(30).optional().or(z.literal("")),
  website: z.string().trim().url("Enter a valid URL.").optional().or(z.literal("")),
  description: z.string().trim().max(2000).optional().or(z.literal("")),
  tagline: z.string().trim().max(140).optional().or(z.literal("")),
  slug: z.string().refine(isValidSlug, "URL must be lowercase letters, numbers and hyphens."),
});
const numOrNull = (min: number, max: number) =>
  z.preprocess((v) => (v === "" || v == null ? undefined : v), z.coerce.number().min(min).max(max).optional());
const locationSchema = z.object({
  locationName: z.string().trim().min(2, "Location name is required.").max(120),
  countryCode: z.string().length(2).optional().or(z.literal("")),
  stateRegion: z.string().trim().max(80).optional().or(z.literal("")),
  city: z.string().trim().max(80).optional().or(z.literal("")),
  addressLine1: z.string().trim().max(200).optional().or(z.literal("")),
  postalCode: z.string().trim().max(20).optional().or(z.literal("")),
  latitude: numOrNull(-90, 90),
  longitude: numOrNull(-180, 180),
});
const seoSchema = z.object({
  keywords: z.string().trim().max(500).optional().or(z.literal("")),
  metaDescription: z.string().trim().max(200).optional().or(z.literal("")),
  facebook: z.string().trim().url().optional().or(z.literal("")),
  instagram: z.string().trim().url().optional().or(z.literal("")),
  twitter: z.string().trim().url().optional().or(z.literal("")),
  linkedin: z.string().trim().url().optional().or(z.literal("")),
  whatsapp: z.string().trim().url().optional().or(z.literal("")),
});

export async function checkSlugAvailability(slug: string): Promise<{ available: boolean; suggested?: string }> {
  if (!isValidSlug(slug)) return { available: false };
  const supabase = await createClient();
  const { data } = await supabase.from("businesses").select("id").eq("slug", slug).maybeSingle();
  if (!data) return { available: true };
  for (let n = 2; n < 100; n++) {
    const candidate = `${slug}-${n}`;
    const { data: other } = await supabase.from("businesses").select("id").eq("slug", candidate).maybeSingle();
    if (!other) return { available: false, suggested: candidate };
  }
  return { available: false };
}

export async function saveDraft(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };
  const supabase = await createClient();
  const draftId = (formData.get("draftId") as string) || crypto.randomUUID();
  const payload = formData.get("payload") as string;
  if (!payload) return { ok: false, message: null, error: "Missing payload." };
  const { error } = await supabase.from("submission_drafts")
    .upsert({ id: draftId, owner_id: user.id, payload, updated_at: new Date().toISOString() });
  if (error) return { ok: false, message: null, error: error.message };
  return { ok: true, message: draftId, error: null };
}

export async function submitBusiness(_prev: ActionState, formData: FormData): Promise<ActionState & { businessId?: string; locationId?: string; slug?: string }> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };
  let parsed: any;
  try { parsed = JSON.parse(formData.get("payload") as string); }
  catch { return { ok: false, message: null, error: "Invalid submission data. Refresh and try again." }; }

  const s1 = basicSchema.safeParse(parsed.step1);
  const s2 = locationSchema.safeParse(parsed.step2);
  const s3 = seoSchema.safeParse(parsed.step3);
  if (!s1.success || !s2.success || !s3.success) {
    const msg = [s1.error?.issues[0]?.message, s2.error?.issues[0]?.message, s3.error?.issues[0]?.message].filter(Boolean).join("; ");
    return { ok: false, message: null, error: msg || "Please review the form." };
  }
  const supabase = await createClient();
  const slugCheck = await checkSlugAvailability(s1.data.slug);
  if (!slugCheck.available) return { ok: false, message: null, error: `URL "${s1.data.slug}" is taken${slugCheck.suggested ? ` - try ${slugCheck.suggested}` : ""}.` };

  let logoUrl: string | null = null;
  if (parsed.logoFile) {
    try {
      const blob = await (await fetch(parsed.logoFile.dataUrl)).blob();
      logoUrl = (await uploadBusinessMedia(user.id, "pending", blob, parsed.logoFile.name, parsed.logoFile.type)).url;
    } catch (e) { return { ok: false, message: null, error: `Logo upload failed: ${(e as Error).message}` }; }
  }

  const { data: biz, error: bizErr } = await supabase.from("businesses").insert({
    owner_id: user.id, name: s1.data.name, slug: s1.data.slug,
    description: s1.data.description || null, tagline: s1.data.tagline || null,
    category_id: s1.data.categoryId, primary_phone: s1.data.phone || null, website: s1.data.website || null,
    logo_url: logoUrl, meta_description: s3.data.metaDescription || null,
    submission_status: "submitted", moderation_status: "pending_review",
    verification_status: "unverified", publication_status: "unpublished",
  }).select("id").single();
  if (bizErr || !biz) return { ok: false, message: null, error: bizErr?.message || "Failed to create business." };

  const { data: loc, error: locErr } = await supabase.from("business_locations").insert({
    business_id: biz.id, name: s2.data.locationName,
    slug: `${s1.data.slug}-${slugify(s2.data.locationName || s2.data.city || "main")}`,
    country_code: s2.data.countryCode || null, state_region: s2.data.stateRegion || null,
    city: s2.data.city || null, address_line1: s2.data.addressLine1 || null, postal_code: s2.data.postalCode || null,
    latitude: s2.data.latitude ?? null, longitude: s2.data.longitude ?? null, is_primary: true,
    moderation_status: "pending_review", verification_status: "unverified", publication_status: "unpublished",
  }).select("id").single();
  if (locErr || !loc) return { ok: false, message: null, error: locErr?.message || "Failed to create location." };

  const kw = (s3.data.keywords || "").split(",").map((s) => s.trim()).filter(Boolean).slice(0, 50);
  if (kw.length) await supabase.from("business_keywords").insert(kw.map((k) => ({ business_id: biz.id, keyword: k })));
  if (parsed.hours?.length) await supabase.from("operating_hours").insert(
    parsed.hours.filter((h: any) => typeof h.weekday === "number").map((h: any) => ({
      business_id: biz.id, weekday: h.weekday, opens_at: h.isClosed ? null : h.opensAt || null,
      closes_at: h.isClosed ? null : h.closesAt || null, is_closed: !!h.isClosed,
    })));
  const socialRows = [
    { p: "facebook", v: s3.data.facebook }, { p: "instagram", v: s3.data.instagram },
    { p: "twitter", v: s3.data.twitter }, { p: "linkedin", v: s3.data.linkedin },
    { p: "whatsapp", v: s3.data.whatsapp }, { p: "website", v: s1.data.website },
  ].filter((r) => r.v);
  if (socialRows.length) await supabase.from("social_links").insert(socialRows.map((r) => ({ business_id: biz.id, platform: r.p, url: r.v })));

  await supabase.from("submission_drafts").delete().eq("id", formData.get("draftId"));
  revalidatePath("/dashboard/businesses");
  return { ok: true, message: "Business submitted for review.", error: null, businessId: biz.id, locationId: loc.id, slug: s1.data.slug };
}

export async function loadDraft(draftId: string | null) {
  if (!draftId) return null;
  const supabase = await createClient();
  const { data } = await supabase.from("submission_drafts").select("payload").eq("id", draftId).maybeSingle();
  return data?.payload ?? null;
}

export async function ensureDraft(draftId: string | null): Promise<string> {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=/dashboard/businesses/new");
  const supabase = await createClient();
  const id = draftId || crypto.randomUUID();
  await supabase.from("submission_drafts").upsert({ id, owner_id: user.id, payload: "{}" }, { onConflict: "id", ignoreDuplicates: true });
  return id;
}
'@

Save-File "src/components/business/wizard/wizard.tsx" @'
"use client";
import { useEffect, useState, useTransition } from "react";
import { useFormStatus } from "react-dom";
import { useRouter } from "next/navigation";
import { CheckCircle2, MapPin, Search, Sparkles } from "lucide-react";
import { Button, Card, Field, Input, Select, Spinner, Textarea } from "@/components/ui";
import { useToast } from "@/components/toast";
import { checkSlugAvailability, submitBusiness, saveDraft } from "@/lib/business/actions";
import type { ActionState } from "@/lib/validation";
import { isValidSlug, slugify } from "@/lib/slug";
import { cn } from "@/lib/utils";

const STEPS = [
  { n: 1, label: "Basic Info", icon: Sparkles },
  { n: 2, label: "Location", icon: MapPin },
  { n: 3, label: "SEO & Discovery", icon: Search },
];
type HoursRow = { weekday: number; opensAt: string; closesAt: string; isClosed: boolean };
const DAYS = ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"];
function defaultHours(): HoursRow[] {
  return DAYS.map((_, i) => ({ weekday: i, opensAt: i === 0 ? "10:00" : "09:00", closesAt: "18:00", isClosed: i === 0 }));
}
type Category = { id: string; name: string };

export function SubmissionWizard({ draftId, categories, initialPayload }: {
  draftId: string; categories: Category[]; initialPayload: any;
}) {
  const router = useRouter();
  const [step, setStep] = useState(1);
  const [state, setState] = useState<ActionState>({ ok: false, message: null, error: null });
  const [saving, startSaving] = useTransition();
  const [slugState, setSlugState] = useState<{ available: boolean | null; suggested?: string }>({ available: null });
  const [logo, setLogo] = useState<{ file: File; dataUrl: string } | null>(null);
  const { push } = useToast();

  const [form, setForm] = useState(() => ({
    step1: {
      name: initialPayload?.step1?.name ?? "", categoryId: initialPayload?.step1?.categoryId ?? categories[0]?.id ?? "",
      phone: initialPayload?.step1?.phone ?? "", website: initialPayload?.step1?.website ?? "",
      description: initialPayload?.step1?.description ?? "", tagline: initialPayload?.step1?.tagline ?? "",
      slug: initialPayload?.step1?.slug ?? "",
    },
    step2: {
      locationName: initialPayload?.step2?.locationName ?? "", countryCode: initialPayload?.step2?.countryCode ?? "NG",
      stateRegion: initialPayload?.step2?.stateRegion ?? "", city: initialPayload?.step2?.city ?? "",
      addressLine1: initialPayload?.step2?.addressLine1 ?? "", postalCode: initialPayload?.step2?.postalCode ?? "",
      latitude: initialPayload?.step2?.latitude ?? "", longitude: initialPayload?.step2?.longitude ?? "",
    },
    step3: {
      keywords: initialPayload?.step3?.keywords ?? "", metaDescription: initialPayload?.step3?.metaDescription ?? "",
      facebook: initialPayload?.step3?.facebook ?? "", instagram: initialPayload?.step3?.instagram ?? "",
      twitter: initialPayload?.step3?.twitter ?? "", linkedin: initialPayload?.step3?.linkedin ?? "",
      whatsapp: initialPayload?.step3?.whatsapp ?? "",
    },
    hours: (initialPayload?.hours as HoursRow[] | undefined) ?? defaultHours(),
  }));

  useEffect(() => {
    if (form.step1.name && !form.step1.slug) setForm((f) => ({ ...f, step1: { ...f.step1, slug: slugify(f.step1.name) } }));
  }, [form.step1.name, form.step1.slug]);

  useEffect(() => {
    const s = form.step1.slug;
    if (!isValidSlug(s)) { setSlugState({ available: null }); return; }
    setSlugState({ available: null });
    const t = setTimeout(async () => {
      const r = await checkSlugAvailability(s);
      setSlugState({ available: r.available, suggested: r.suggested });
    }, 400);
    return () => clearTimeout(t);
  }, [form.step1.slug]);

  useEffect(() => {
    const t = setTimeout(() => {
      startSaving(async () => {
        const fd = new FormData();
        fd.set("draftId", draftId);
        fd.set("payload", JSON.stringify({ ...form, logoFile: logo ? { dataUrl: logo.dataUrl, name: logo.file.name, type: logo.file.type } : undefined }));
        await saveDraft({ ok: false, message: null, error: null }, fd);
      });
    }, 1500);
    return () => clearTimeout(t);
  }, [form, logo, draftId]);

  function set<K extends keyof typeof form>(k: K, v: (typeof form)[K]) { setForm((f) => ({ ...f, [k]: v })); }

  async function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const fd = new FormData(e.currentTarget);
    fd.set("draftId", draftId);
    const r = await submitBusiness({ ok: false, message: null, error: null }, fd);
    setState(r);
    if (r.ok && r.slug) router.push(`/biz/${r.slug}?pending=1`);
    if (r.error) push(r.error, "error");
    if (r.message && r.ok) push(r.message, "success");
  }

  const nextDisabled = step === 1 ? !form.step1.name || !form.step1.slug || slugState.available === false
    : step === 2 ? !form.step2.locationName || !form.step2.city : false;

  return (
    <Card className="overflow-hidden">
      <div className="border-b border-line bg-soft px-4 py-3 md:px-6">
        <ol className="flex items-center gap-1 md:gap-2">
          {STEPS.map((s, i) => {
            const Icon = s.icon; const active = step === s.n; const done = step > s.n;
            return (
              <li key={s.n} className="flex flex-1 items-center gap-1">
                <span className={cn("flex h-8 w-8 items-center justify-center rounded-full text-xs font-bold",
                  done ? "bg-green-600 text-white" : active ? "bg-primary-600 text-white" : "bg-white text-navy-600 ring-1 ring-line")}>
                  {done ? <CheckCircle2 className="size-4" /> : s.n}
                </span>
                <span className={cn("hidden text-xs font-semibold md:inline", active ? "text-primary-700" : "text-navy-600")}>
                  <Icon className="mr-1 inline size-3.5" />{s.label}
                </span>
                {i < STEPS.length - 1 && <span className="mx-1 h-px flex-1 bg-line md:mx-2" aria-hidden />}
              </li>
            );
          })}
        </ol>
      </div>
      <form onSubmit={onSubmit} className="space-y-5 p-4 md:p-6">
        <input type="hidden" name="draftId" value={draftId} />
        <input type="hidden" name="payload" value={JSON.stringify({ ...form, logoFile: logo ? { dataUrl: logo.dataUrl, name: logo.file.name, type: logo.file.type } : undefined })} />
        {step === 1 && <Step1 form={form.step1} set={(v) => set("step1", v)} categories={categories} logo={logo} onLogoChange={setLogo} slugState={slugState} />}
        {step === 2 && <Step2 form={form.step2} set={(v) => set("step2", v)} businessName={form.step1.name} />}
        {step === 3 && <Step3 form={form.step3} set={(v) => set("step3", v)} hours={form.hours} setHours={(v) => set("hours", v)} />}
        {state.error && <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{state.error}</p>}
        {state.message && <p role="status" className="rounded-lg bg-green-50 p-3 text-sm text-green-700">{state.message}</p>}
        <div className="flex flex-wrap items-center justify-between gap-2 border-t border-line pt-4">
          <p className="text-xs text-navy-600">Draft auto-saves. Your progress is preserved if you close this page.</p>
          <div className="flex gap-2">
            {step > 1 && <Button type="button" variant="outline" onClick={() => setStep(step - 1)}>Back</Button>}
            {step < 3 ? <Button type="button" onClick={() => setStep(step + 1)} disabled={nextDisabled}>Next</Button> : <SubmitButton disabled={saving} />}
          </div>
        </div>
      </form>
    </Card>
  );
}

function SubmitButton({ disabled }: { disabled?: boolean }) {
  const { pending } = useFormStatus();
  return <Button type="submit" disabled={disabled || pending}>{pending && <Spinner />} Submit for review</Button>;
}

function Step1({ form, set, categories, logo, onLogoChange, slugState }: any) {
  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">Basic information</h2>
      <div className="grid gap-4 md:grid-cols-2">
        <Field label="Business name" htmlFor="name"><Input id="name" required maxLength={120} value={form.name} onChange={(e) => set({ ...form, name: e.target.value })} /></Field>
        <Field label="Category" htmlFor="categoryId">
          <Select id="categoryId" required value={form.categoryId} onChange={(e) => set({ ...form, categoryId: e.target.value })}>
            {categories.map((c: Category) => <option key={c.id} value={c.id}>{c.name}</option>)}
          </Select>
        </Field>
        <Field label="Primary phone" htmlFor="phone"><Input id="phone" type="tel" maxLength={30} value={form.phone} onChange={(e) => set({ ...form, phone: e.target.value })} /></Field>
        <Field label="Website" htmlFor="website"><Input id="website" type="url" value={form.website} onChange={(e) => set({ ...form, website: e.target.value })} placeholder="https://" /></Field>
      </div>
      <Field label="Tagline (optional)" htmlFor="tagline"><Input id="tagline" maxLength={140} value={form.tagline} onChange={(e) => set({ ...form, tagline: e.target.value })} /></Field>
      <Field label="Description" htmlFor="description"><Textarea id="description" rows={4} maxLength={2000} value={form.description} onChange={(e) => set({ ...form, description: e.target.value })} /></Field>
      <div className="grid gap-4 md:grid-cols-[160px_1fr]">
        <div>
          <p className="mb-1.5 text-sm font-medium text-navy-900">Logo</p>
          <label className="grid aspect-square cursor-pointer place-items-center overflow-hidden rounded-lg border-2 border-dashed border-line bg-soft text-xs text-navy-600 hover:border-primary-600">
            {logo ? <img src={logo.dataUrl} alt="logo preview" className="h-full w-full object-cover" /> : <span className="px-2 text-center">Click to upload</span>}
            <input type="file" accept="image/*" hidden onChange={(e) => {
              const f = e.target.files?.[0]; if (!f) return;
              const r = new FileReader(); r.onload = () => onLogoChange({ file: f, dataUrl: r.result as string }); r.readAsDataURL(f);
            }} />
          </label>
        </div>
        <Field label="Public URL preview" htmlFor="slug">
          <div className="flex items-center rounded-lg border border-line bg-white px-3 text-sm">
            <span className="shrink-0 text-navy-600">/biz/</span>
            <Input id="slug" required value={form.slug} onChange={(e) => set({ ...form, slug: slugify(e.target.value) })} className="h-11 border-0 px-1 focus:outline-none" />
          </div>
          {form.slug && slugState.available === true && <p className="mt-1 text-xs text-green-700">Available</p>}
          {form.slug && slugState.available === false && (
            <p className="mt-1 text-xs text-red-600">Taken{slugState.suggested ? ". Try " : ""}
              {slugState.suggested && <button type="button" onClick={() => set({ ...form, slug: slugState.suggested })} className="font-semibold text-primary-700">{slugState.suggested}</button>}
            </p>
          )}
        </Field>
      </div>
    </div>
  );
}

function Step2({ form, set, businessName }: any) {
  function pickFromMap() {
    if (!navigator.geolocation) return;
    navigator.geolocation.getCurrentPosition(
      (pos) => set({ ...form, latitude: String(pos.coords.latitude.toFixed(6)), longitude: String(pos.coords.longitude.toFixed(6)) }),
      () => alert("Could not access location. Enter coordinates or choose a city manually."),
      { enableHighAccuracy: true, timeout: 10000 });
  }
  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">Location</h2>
      <Field label="Location name" htmlFor="locationName">
        <Input id="locationName" required maxLength={120} value={form.locationName} onChange={(e) => set({ ...form, locationName: e.target.value })} placeholder={businessName ? `e.g. ${businessName} - Lagos` : "Main branch"} />
      </Field>
      <div className="grid gap-4 md:grid-cols-3">
        <Field label="Country" htmlFor="countryCode">
          <Select id="countryCode" value={form.countryCode} onChange={(e) => set({ ...form, countryCode: e.target.value })}>
            <option value="NG">Nigeria</option><option value="GH">Ghana</option><option value="GB">United Kingdom</option><option value="US">United States</option>
          </Select>
        </Field>
        <Field label="State / region" htmlFor="stateRegion"><Input id="stateRegion" maxLength={80} value={form.stateRegion} onChange={(e) => set({ ...form, stateRegion: e.target.value })} /></Field>
        <Field label="City" htmlFor="city"><Input id="city" required maxLength={80} value={form.city} onChange={(e) => set({ ...form, city: e.target.value })} /></Field>
      </div>
      <Field label="Street address" htmlFor="addressLine1"><Input id="addressLine1" maxLength={200} value={form.addressLine1} onChange={(e) => set({ ...form, addressLine1: e.target.value })} /></Field>
      <div className="grid gap-4 md:grid-cols-3">
        <Field label="Postal code" htmlFor="postalCode"><Input id="postalCode" maxLength={20} value={form.postalCode} onChange={(e) => set({ ...form, postalCode: e.target.value })} /></Field>
        <Field label="Latitude" htmlFor="latitude"><Input id="latitude" type="number" step="any" value={form.latitude} onChange={(e) => set({ ...form, latitude: e.target.value })} /></Field>
        <Field label="Longitude" htmlFor="longitude"><Input id="longitude" type="number" step="any" value={form.longitude} onChange={(e) => set({ ...form, longitude: e.target.value })} /></Field>
      </div>
      <Button type="button" variant="outline" onClick={pickFromMap}><MapPin className="size-4" /> Use my current location</Button>
    </div>
  );
}

function Step3({ form, set, hours, setHours }: any) {
  return (
    <div className="space-y-4">
      <h2 className="text-lg font-extrabold text-navy-900">SEO & discovery</h2>
      <Field label="Keywords (comma-separated)" htmlFor="keywords"><Input id="keywords" maxLength={500} value={form.keywords} onChange={(e) => set({ ...form, keywords: e.target.value })} /></Field>
      <Field label="Meta description (max 200)" htmlFor="metaDescription"><Textarea id="metaDescription" rows={2} maxLength={200} value={form.metaDescription} onChange={(e) => set({ ...form, metaDescription: e.target.value })} /></Field>
      <div>
        <p className="mb-2 text-sm font-bold text-navy-900">Operating hours</p>
        <div className="space-y-1.5 rounded-lg border border-line p-3">
          {hours.map((h: HoursRow) => (
            <div key={h.weekday} className="grid grid-cols-[100px_1fr_auto] items-center gap-2">
              <span className="text-xs font-semibold text-navy-700">{DAYS[h.weekday]}</span>
              {h.isClosed ? <span className="text-xs text-navy-600">Closed</span> : (
                <div className="flex items-center gap-2">
                  <Input type="time" value={h.opensAt} className="h-9" onChange={(e) => { const n = [...hours]; n[h.weekday] = { ...h, opensAt: e.target.value }; setHours(n); }} />
                  <span className="text-xs text-navy-600">to</span>
                  <Input type="time" value={h.closesAt} className="h-9" onChange={(e) => { const n = [...hours]; n[h.weekday] = { ...h, closesAt: e.target.value }; setHours(n); }} />
                </div>
              )}
              <label className="flex items-center gap-1 text-xs text-navy-600">
                <input type="checkbox" checked={h.isClosed} onChange={(e) => { const n = [...hours]; n[h.weekday] = { ...h, isClosed: e.target.checked }; setHours(n); }} /> Closed
              </label>
            </div>
          ))}
        </div>
      </div>
      <div className="grid gap-3 md:grid-cols-2">
        {[["facebook","Facebook"],["instagram","Instagram"],["twitter","X / Twitter"],["linkedin","LinkedIn"],["whatsapp","WhatsApp"]].map(([k, label]) => (
          <Field key={k} label={`${label} URL`} htmlFor={k}>
            <Input id={k} type="url" value={form[k]} onChange={(e) => set({ ...form, [k]: e.target.value })} placeholder="https://" />
          </Field>
        ))}
      </div>
    </div>
  );
}
'@

Save-File "src/app/(dashboard)/dashboard/businesses/new/page.tsx" @'
import type { Metadata } from "next";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { ensureDraft, loadDraft } from "@/lib/business/actions";
import { SubmissionWizard } from "@/components/business/wizard/wizard";

export const metadata: Metadata = { title: "Add a business" };

export default async function NewBusinessPage({ searchParams }: { searchParams: Promise<{ draft?: string }> }) {
  await requireUser("/dashboard/businesses/new");
  const supabase = await createClient();
  const { data: cats } = await supabase.from("business_categories").select("id,name").eq("is_active", true).order("sort_order");
  const { draft } = await searchParams;
  const draftId = await ensureDraft(draft ?? null);
  const initial = await loadDraft(draftId);
  let initialPayload: unknown = null;
  if (typeof initial === "string") { try { initialPayload = JSON.parse(initial); } catch { initialPayload = null; } }
  return (
    <div className="space-y-3">
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Add a business</h1>
        <p className="text-sm text-navy-600">Step-by-step submission. Draft saves automatically.</p>
      </div>
      <SubmissionWizard draftId={draftId} categories={(cats ?? []).map((c) => ({ id: c.id, name: c.name }))} initialPayload={initialPayload} />
    </div>
  );
}
'@

Save-File "src/app/(public)/biz/[slug]/review-form.tsx" @'
"use client";
import { useActionState, useEffect } from "react";
import { submitReview } from "@/lib/customer/actions";
import { initialActionState } from "@/lib/validation";
import { Button, Field, Input, Spinner, Textarea } from "@/components/ui";
import { useToast } from "@/components/toast";

export function ReviewForm({ businessId }: { businessId: string }) {
  const [state, action, pending] = useActionState(submitReview, initialActionState);
  const { push } = useToast();
  useEffect(() => {
    if (state.ok && state.message) push(state.message, "success");
    if (state.error) push(state.error, "error");
  }, [state, push]);
  return (
    <form id="write-review" action={action} className="space-y-3 rounded-xl border border-line bg-soft p-4">
      <input type="hidden" name="businessId" value={businessId} />
      <p className="text-sm font-extrabold text-navy-900">Write a review</p>
      <Field label="Rating (1-5)" htmlFor="rating"><Input id="rating" name="rating" type="number" min={1} max={5} defaultValue={5} required /></Field>
      <Field label="Title (optional)" htmlFor="title"><Input id="title" name="title" maxLength={120} /></Field>
      <Field label="Your experience" htmlFor="body"><Textarea id="body" name="body" rows={4} minLength={10} maxLength={2000} required /></Field>
      <Button type="submit" disabled={pending}>{pending && <Spinner />} Submit review</Button>
    </form>
  );
}
'@

Save-File "src/app/(public)/biz/[slug]/page.tsx" @'
import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Image from "next/image";
import Link from "next/link";
import { BadgeCheck, Clock, Globe, MapPin, MessageSquare, Phone } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { recordEvent } from "@/lib/analytics";
import { businessMetadata, localBusinessJsonLd, siteUrl } from "@/lib/seo";
import { getMySavedBusinessIds, getMyFollowedBusinessIds } from "@/lib/customer/actions";
import { getCurrentUser } from "@/lib/auth/guards";
import { Badge, ButtonLink, Card, Stars, buttonClasses } from "@/components/ui";
import { BusinessGallery } from "@/components/gallery/business-gallery";
import { ProfileActions } from "./actions";
import { ReviewForm } from "./review-form";

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params;
  const supabase = await createClient();
  const { data: b } = await supabase.from("businesses")
    .select("name,slug,tagline,description,meta_description,logo_url,cover_image_url,verification_status,business_categories(name)")
    .eq("slug", slug).eq("publication_status", "published").eq("moderation_status", "approved").maybeSingle();
  if (!b) return { title: "Business not found" };
  const cat = (b.business_categories as { name?: string } | null)?.name ?? null;
  return businessMetadata({ name: b.name, slug: b.slug, tagline: b.tagline, description: b.description,
    metaDescription: b.meta_description, logoUrl: b.logo_url, coverImageUrl: b.cover_image_url,
    categoryName: cat, verified: b.verification_status === "verified" });
}

export default async function BusinessProfilePage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const supabase = await createClient();
  const user = await getCurrentUser();
  const { data: b } = await supabase.from("businesses").select(`
    id, owner_id, name, slug, tagline, description, logo_url, cover_image_url, primary_phone, website,
    verification_status, moderation_status, publication_status, meta_description,
    category:business_categories(id, name, slug),
    primary_location:business_locations!inner(id, name, address_line1, city, state_region, country_code, postal_code, latitude, longitude),
    keywords:business_keywords(keyword), hours:operating_hours(weekday, opens_at, closes_at, is_closed), social:social_links(platform, url)
  `).eq("slug", slug).eq("primary_location.is_primary", true).maybeSingle();

  const isOwner = !!user && !!b && b.owner_id === user.id;
  const isLive = !!b && b.publication_status === "published" && b.moderation_status === "approved";
  if (!b || (!isLive && !isOwner)) notFound();
  if (!isLive && isOwner) {
    return (
      <div className="mx-auto max-w-3xl px-4 py-10">
        <Card className="p-8 text-center">
          <Badge tone="accent" className="mb-3">Pending review</Badge>
          <h1 className="text-xl font-extrabold text-navy-900">{b.name}</h1>
          <p className="mt-2 text-sm text-navy-600">Your business is waiting for admin approval.</p>
          <ButtonLink href="/dashboard/businesses" className="mt-4">Back to my businesses</ButtonLink>
        </Card>
      </div>
    );
  }

  const loc = (b.primary_location as any[])[0];
  const keywords = (b.keywords as any[]).map((k: any) => k.keyword);
  const hours = b.hours as any[];
  const social = b.social as any[];
  const { data: products } = await supabase.from("products").select("*").eq("business_id", b.id).eq("is_active", true).order("created_at", { ascending: false });
  const { data: media } = await supabase.from("business_media").select("*").eq("business_id", b.id).order("sort_order");
  const { data: reviews } = await supabase.from("reviews").select("id,rating,title,body,created_at,author:profiles(full_name)").eq("business_id", b.id).eq("moderation_status", "approved").order("created_at", { ascending: false }).limit(20);
  const saved = await getMySavedBusinessIds();
  const followed = await getMyFollowedBusinessIds();
  await recordEvent({ businessId: b.id, eventType: "view", request: { ip: null, userAgent: null }, referrer: null });

  const jsonLd = localBusinessJsonLd({ name: b.name, slug: b.slug, description: b.description, tagline: b.tagline,
    phone: b.primary_phone, website: b.website, logoUrl: b.logo_url, coverImageUrl: b.cover_image_url,
    addressLine1: loc?.address_line1, city: loc?.city, state: loc?.state_region, postalCode: loc?.postal_code,
    country: loc?.country_code, latitude: loc?.latitude, longitude: loc?.longitude,
    hours: hours.map((h: any) => ({ weekday: h.weekday, opensAt: h.opens_at, closesAt: h.closes_at, isClosed: h.is_closed })) });
  const galleryImages = (media ?? []).map((m: any) => ({ src: m.public_url, alt: m.title ?? b.name, caption: m.caption }));
  const reviewRows = (reviews ?? []) as { id: string; rating: number; title: string | null; body: string; author: { full_name: string | null } | null }[];
  const avgRating = reviewRows.length ? Math.round((reviewRows.reduce((a, r) => a + r.rating, 0) / reviewRows.length) * 10) / 10 : 0;

  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }} />
      <link rel="canonical" href={siteUrl(`/biz/${b.slug}`)} />
      <div className="border-b border-line bg-soft">
        <div className="mx-auto max-w-7xl px-4 py-3 text-xs text-navy-600 lg:px-6">
          <Link href="/" className="hover:text-brand-700">Home</Link><span className="mx-1">/</span>
          <Link href="/categories" className="hover:text-brand-700">Categories</Link>
          {(b.category as any) && (<><span className="mx-1">/</span><Link href={`/categories#${(b.category as any).slug}`} className="hover:text-brand-700">{(b.category as any).name}</Link></>)}
          <span className="mx-1">/</span><span className="text-navy-900">{b.name}</span>
        </div>
      </div>
      <div className="mx-auto max-w-7xl px-4 py-6 lg:grid lg:grid-cols-[minmax(0,1fr)_320px] lg:gap-8 lg:px-6">
        <div className="space-y-6">
          <div className="relative h-40 overflow-hidden rounded-xl bg-navy-900 md:h-60">
            {b.cover_image_url ? <Image src={b.cover_image_url} alt="" fill className="object-cover" sizes="(max-width:1024px) 100vw, 70vw" />
              : <div className="absolute inset-0 bg-gradient-to-br from-brand-600 via-primary-600 to-navy-900" aria-hidden />}
            {b.logo_url && <div className="absolute -bottom-10 left-4 size-20 overflow-hidden rounded-xl border-4 border-white bg-white shadow-lg md:-bottom-12 md:size-24"><img src={b.logo_url} alt="" className="size-full object-cover" /></div>}
          </div>
          <div className={b.logo_url ? "pt-12 md:pt-14" : ""}>
            <div className="flex items-center gap-2">
              <h1 className="text-2xl font-extrabold text-navy-900 md:text-3xl">{b.name}</h1>
              {b.verification_status === "verified" && <Badge tone="brand"><BadgeCheck className="size-3" /> Verified</Badge>}
            </div>
            {b.tagline && <p className="mt-1 text-sm text-navy-600 md:text-base">{b.tagline}</p>}
            <div className="mt-2 flex flex-wrap items-center gap-3 text-sm text-navy-600">
              {(b.category as any) && <span className="rounded-full bg-primary-50 px-2.5 py-1 text-xs font-semibold text-primary-700">{(b.category as any).name}</span>}
              {reviewRows.length > 0 && <Stars rating={avgRating} reviewsLabel={String(reviewRows.length)} />}
              {loc && <span className="flex items-center gap-1"><MapPin className="size-4 text-primary-600" />{[loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ")}</span>}
            </div>
            <div className="mt-5">
              <ProfileActions businessId={b.id} slug={b.slug} phone={b.primary_phone} website={b.website}
                saved={saved.has(b.id)} following={followed.has(b.id)} lat={loc?.latitude ?? null} lng={loc?.longitude ?? null} />
            </div>
            {b.description && <section className="mt-6"><h2 className="mb-2 text-sm font-extrabold text-navy-900">About</h2><p className="whitespace-pre-line text-sm leading-6 text-navy-700">{b.description}</p></section>}
            {keywords.length > 0 && <div className="mt-4 flex flex-wrap gap-1.5">{keywords.map((k) => <span key={k} className="rounded-full bg-soft px-2 py-0.5 text-xs font-medium text-navy-700">#{k}</span>)}</div>}
          </div>
          {galleryImages.length > 0 && <section><h2 className="mb-3 text-sm font-extrabold text-navy-900">Photos</h2><BusinessGallery images={galleryImages} /></section>}
          {(products ?? []).length > 0 && (
            <section>
              <h2 className="mb-3 text-sm font-extrabold text-navy-900">Products &amp; Services</h2>
              <div className="grid grid-cols-2 gap-3 md:grid-cols-3">
                {(products ?? []).map((p: any) => (
                  <Card key={p.id} className="overflow-hidden">
                    {p.image_url && <div className="relative h-24"><Image src={p.image_url} alt={p.title} fill className="object-cover" sizes="(max-width:768px) 50vw, 25vw" /></div>}
                    <div className="p-3">
                      <p className="line-clamp-1 text-sm font-bold text-navy-900">{p.title}</p>
                      {typeof p.price === "number" && p.price > 0 && <p className="mt-0.5 text-xs font-semibold text-brand-700">{p.currency_code ?? ""} {p.price.toLocaleString()}</p>}
                      {p.description && <p className="mt-1 line-clamp-2 text-xs text-navy-600">{p.description}</p>}
                      {p.external_link && <a href={p.external_link} target="_blank" rel="noopener" className="mt-2 inline-block text-xs font-semibold text-primary-700">Inquire →</a>}
                    </div>
                  </Card>
                ))}
              </div>
            </section>
          )}
          {hours.length > 0 && (
            <section>
              <h2 className="mb-3 flex items-center gap-1 text-sm font-extrabold text-navy-900"><Clock className="size-4 text-primary-600" /> Hours</h2>
              <div className="rounded-lg border border-line p-3 text-sm">
                {["Sun","Mon","Tue","Wed","Thu","Fri","Sat"].map((d, i) => {
                  const h = hours.find((x: any) => x.weekday === i);
                  return <div key={i} className="flex items-center justify-between border-b border-line py-1 last:border-0"><span className="w-12 text-xs font-semibold text-navy-700">{d}</span><span className="text-xs text-navy-600">{h?.is_closed || !h?.opens_at ? "Closed" : `${h.opens_at.slice(0,5)} - ${h.closes_at.slice(0,5)}`}</span></div>;
                })}
              </div>
            </section>
          )}
          <section>
            <h2 className="mb-3 flex items-center gap-1 text-sm font-extrabold text-navy-900"><MessageSquare className="size-4 text-primary-600" /> Reviews ({reviewRows.length})</h2>
            {reviewRows.length === 0 ? <p className="rounded-lg bg-soft p-4 text-sm text-navy-600">No reviews yet. Be the first.</p> : (
              <div className="space-y-3">{reviewRows.map((r) => (
                <Card key={r.id} className="p-4">
                  <div className="flex items-center justify-between"><p className="text-sm font-bold text-navy-900">{r.author?.full_name ?? "Reviewer"}</p><Stars rating={r.rating} /></div>
                  {r.title && <p className="mt-1 text-sm font-semibold text-navy-900">{r.title}</p>}
                  <p className="mt-1 whitespace-pre-line text-sm text-navy-700">{r.body}</p>
                </Card>))}
              </div>
            )}
            {user && <div className="mt-4"><ReviewForm businessId={b.id} /></div>}
          </section>
        </div>
        <aside className="hidden space-y-4 lg:block" aria-label="Business sidebar">
          <Card className="p-5">
            <p className="mb-3 text-sm font-extrabold text-navy-900">Contact</p>
            <div className="space-y-2 text-sm">
              {b.primary_phone && <a href={`tel:${b.primary_phone}`} className="flex items-center gap-2 text-navy-700 hover:text-brand-700"><Phone className="size-4 text-primary-600" /> {b.primary_phone}</a>}
              {b.website && <a href={b.website} target="_blank" rel="noopener" className="flex items-center gap-2 text-navy-700 hover:text-brand-700"><Globe className="size-4 text-primary-600" /> Website</a>}
              {loc && <p className="flex items-start gap-2 text-navy-700"><MapPin className="mt-0.5 size-4 shrink-0 text-primary-600" />{[loc.address_line1, loc.city, loc.state_region, loc.country_code].filter(Boolean).join(", ")}</p>}
            </div>
            {social.length > 0 && <div className="mt-3 flex flex-wrap gap-2 border-t border-line pt-3">{social.map((s: any, i: number) => <a key={i} href={s.url} target="_blank" rel="noopener" className="rounded-lg bg-soft px-2 py-1 text-xs font-semibold capitalize text-navy-700 hover:bg-primary-50 hover:text-primary-700">{s.platform}</a>)}</div>}
          </Card>
          {loc?.latitude != null && loc?.longitude != null && (
            <Card className="overflow-hidden">
              <div className="h-56">
                <iframe title={`Map of ${b.name}`} width="100%" height="100%" style={{ border: 0 }} loading="lazy"
                  src={`https://www.openstreetmap.org/export/embed.html?bbox=${loc.longitude - 0.01},${loc.latitude - 0.01},${loc.longitude + 0.01},${loc.latitude + 0.01}&layer=mapnik&marker=${loc.latitude},${loc.longitude}`} />
              </div>
              <div className="p-3"><a href={`https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}`} target="_blank" rel="noopener" className={buttonClasses("primary", "sm", "w-full")}>Get directions</a></div>
            </Card>
          )}
        </aside>
      </div>
    </>
  );
}
'@

# Privacy salt (only if missing)
$f = Join-Path $root '.env.local'
$c = @(Get-Content $f)
if (-not ($c -match '^\s*VISITOR_HASH_SALT\s*=')) {
  $c += 'VISITOR_HASH_SALT=' + [guid]::NewGuid().ToString('N')
  [System.IO.File]::WriteAllLines($f, $c, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "added VISITOR_HASH_SALT"
} else { Write-Host "VISITOR_HASH_SALT already present" }

Write-Host "Phase 2 patch applied." -ForegroundColor Green