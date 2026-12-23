# Apply-ProductManager.ps1
$ErrorActionPreference = "Stop"
if (-not (Test-Path "package.json")) { throw "Run from repo root." }
function Write-Utf8([string]$p, [string]$c) {
  $d = Split-Path -Parent $p
  if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
  [System.IO.File]::WriteAllText($p, $c, [System.Text.UTF8Encoding]::new($false))
  Write-Host "  wrote $p" -ForegroundColor Green
}

$CURRENCIES = @("NGN","GHS","KES","ZAR","USD","GBP","EUR","CAD","AUD","INR","CNY","EGP","TZS","UGX","RWF","ETB","ZMW","BWP","XOF","XAF","MAD","TND","DZD") | ForEach-Object { "`"$_`"" } 
$curList = ($CURRENCIES -join ", ")

# ---------- page ----------
$page = @"
import Link from "next/link";
import Image from "next/image";
import { redirect } from "next/navigation";
import { Package, Plus, Pencil, Trash2, ToggleLeft, ToggleRight } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { Card, buttonClasses, Badge, SectionHeader } from "@/components/ui";
import { saveProduct, deleteProduct, toggleProduct } from "./actions";

const CURRENCIES = [$curList];
const COUNTRY_CURRENCY: Record<string, string> = {
  NG: "NGN", GH: "GHS", KE: "KES", ZA: "ZAR", US: "USD", GB: "GBP", CA: "CAD", AU: "AUD",
  DE: "EUR", FR: "EUR", IT: "EUR", ES: "EUR", IE: "EUR", NL: "EUR", PT: "EUR", GR: "EUR", FI: "EUR",
  IN: "INR", CN: "CNY", EG: "EGP", TZ: "TZS", UG: "UGX", RW: "RWF", ET: "ETB", ZM: "ZMW",
  BW: "BWP", SN: "XOF", CM: "XAF", MA: "MAD", TN: "TND", DZ: "DZD",
};

async function defaultCurrency(supabase: any, businessId: string): Promise<string> {
  try {
    const { data: loc } = await supabase.from("business_locations")
      .select("country_code").eq("business_id", businessId).eq("is_primary", true).maybeSingle();
    const cc = (loc as any)?.country_code ?? null;
    if (cc) {
      const { data: c, error } = await supabase.from("countries").select("*").eq("code", cc).maybeSingle();
      if (!error && c) {
        const row = c as any;
        const cur = row.currency_code ?? row.currency ?? row.code_currency ?? null;
        if (cur) return String(cur).toUpperCase();
      }
      if (COUNTRY_CURRENCY[cc]) return COUNTRY_CURRENCY[cc];
    }
  } catch {}
  return "NGN";
}

export default async function ProductsPage({ searchParams }: { searchParams: Promise<{ b?: string; edit?: string; saved?: string }> }) {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=/dashboard/products");
  const sp = await searchParams;
  const supabase = await createClient();
  const { data: biz } = await supabase.from("businesses").select("id,name,slug").eq("owner_id", user.id);
  const businesses = (biz ?? []) as any[];
  if (!businesses.length) return (
    <div className="mx-auto max-w-3xl px-4 py-8"><SectionHeader title="Products & Deals" /><Card className="p-6 text-sm text-navy-600">Add a business first.</Card></div>
  );
  const active = businesses.find((x) => x.id === sp.b) ?? businesses[0];
  const { data: prod } = await supabase.from("products").select("*").eq("business_id", active.id).order("sort_order");
  const products = (prod ?? []) as any[];
  const editing = products.find((p) => p.id === sp.edit) ?? null;
  const { data: media } = await supabase.from("business_media").select("public_url,title").eq("business_id", active.id).order("created_at", { ascending: false });
  const library = (media ?? []) as any[];
  const cur = await defaultCurrency(supabase, active.id);

  return (
    <div className="mx-auto max-w-5xl px-4 py-8">
      <SectionHeader title="Products & Deals" subtitle="Create products with prices; currency defaults to your location's country." action={<Link href="/dashboard/media" className={buttonClasses("outline", "sm")}>Upload photos</Link>} />
      {sp.saved && <Card className="mb-4 border-emerald-200 bg-emerald-50 p-3 text-sm text-emerald-800">Product saved.</Card>}
      <div className="mb-4 flex flex-wrap gap-2">
        {businesses.map((x) => (
          <Link key={x.id} href={`/dashboard/products?b=${x.id}`} className={buttonClasses(x.id === active.id ? "primary" : "outline", "sm")}>{x.name}</Link>
        ))}
      </div>

      <div className="grid gap-6 lg:grid-cols-[1fr_360px]">
        <Card className="p-5">
          <h2 className="mb-3 flex items-center gap-2 text-sm font-extrabold text-navy-900"><Plus className="size-4 text-primary-600" /> {editing ? "Edit product" : "New product"}</h2>
          <form action={saveProduct} className="space-y-4">
            <input type="hidden" name="business_id" value={active.id} />
            {editing && <input type="hidden" name="product_id" value={editing.id} />}
            <div>
              <label className="mb-1 block text-xs font-bold text-navy-900">Title</label>
              <input name="title" required defaultValue={editing?.title ?? ""} className="w-full rounded-lg border border-line px-3 py-2 text-sm" />
            </div>
            <div>
              <label className="mb-1 block text-xs font-bold text-navy-900">Description</label>
              <textarea name="description" rows={3} defaultValue={editing?.description ?? ""} className="w-full rounded-lg border border-line px-3 py-2 text-sm" />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="mb-1 block text-xs font-bold text-navy-900">Price</label>
                <input name="price" type="number" min="0" step="any" defaultValue={editing?.price ?? ""} className="w-full rounded-lg border border-line px-3 py-2 text-sm" />
              </div>
              <div>
                <label className="mb-1 block text-xs font-bold text-navy-900">Currency (default {cur})</label>
                <select name="currency" defaultValue={editing?.currency_code ?? cur} className="w-full rounded-lg border border-line px-3 py-2 text-sm">
                  {CURRENCIES.map((c) => <option key={c} value={c}>{c}</option>)}
                </select>
              </div>
            </div>
            <div>
              <label className="mb-1 block text-xs font-bold text-navy-900">Image from your Media Library</label>
              {library.length ? (
                <div className="grid grid-cols-4 gap-2">
                  {library.map((m, i) => (
                    <label key={i} className="relative block cursor-pointer overflow-hidden rounded-lg border border-line">
                      <input type="radio" name="library_image" value={m.public_url} defaultChecked={editing?.image_url === m.public_url} className="peer sr-only" />
                      <div className="relative h-16"><Image src={m.public_url} alt={m.title ?? ""} fill className="object-cover" sizes="80px" /></div>
                      <div className="pointer-events-none absolute inset-0 hidden peer-checked:block peer-checked:ring-2 peer-checked:ring-primary-600" />
                    </label>
                  ))}
                </div>
              ) : (<p className="text-xs text-navy-500">No photos yet - upload in Media Manager.</p>)}
              <input name="image_url" defaultValue="" placeholder="or paste an image URL" className="mt-2 w-full rounded-lg border border-line px-3 py-2 text-sm" />
            </div>
            <div>
              <label className="mb-1 block text-xs font-bold text-navy-900">Order / inquire link (website or WhatsApp)</label>
              <input name="external_link" defaultValue={editing?.external_link ?? ""} placeholder="https://..." className="w-full rounded-lg border border-line px-3 py-2 text-sm" />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="mb-1 block text-xs font-bold text-navy-900">Sort order</label>
                <input name="sort_order" type="number" defaultValue={editing?.sort_order ?? (products.length + 1)} className="w-full rounded-lg border border-line px-3 py-2 text-sm" />
              </div>
              <label className="flex items-end gap-2 pb-2 text-sm text-navy-700">
                <input type="checkbox" name="is_active" defaultChecked={editing ? editing.is_active !== false : true} /> Visible on profile
              </label>
            </div>
            <button type="submit" className={buttonClasses("primary", "md")}>{editing ? "Update product" : "Add product"}</button>
            {editing && <Link href={`/dashboard/products?b=${active.id}`} className={buttonClasses("ghost", "md")}>Cancel edit</Link>}
          </form>
        </Card>

        <div className="space-y-2">
          <h2 className="flex items-center gap-2 text-sm font-extrabold text-navy-900"><Package className="size-4 text-primary-600" /> Existing ({products.length})</h2>
          {!products.length && <Card className="p-4 text-sm text-navy-600">No products yet.</Card>}
          {products.map((p) => (
            <Card key={p.id} className="flex items-center gap-3 p-3">
              <div className="relative h-12 w-12 shrink-0 overflow-hidden rounded-lg bg-soft">
                {p.image_url && <Image src={p.image_url} alt="" fill className="object-cover" sizes="48px" />}
              </div>
              <div className="min-w-0 flex-1">
                <p className="line-clamp-1 text-sm font-bold text-navy-900">{p.title}</p>
                <p className="text-xs text-navy-600">{p.currency_code ?? cur} {typeof p.price === "number" ? p.price.toLocaleString() : "-"}</p>
              </div>
              <Badge tone={p.is_active === false ? "neutral" : "success"}>{p.is_active === false ? "hidden" : "live"}</Badge>
              <div className="flex gap-1">
                <form action={toggleProduct}><input type="hidden" name="product_id" value={p.id} /><input type="hidden" name="active" value={p.is_active === false ? "true" : "false"} /><button aria-label="toggle" className="text-navy-500 hover:text-navy-900">{p.is_active === false ? <ToggleLeft className="size-4" /> : <ToggleRight className="size-4 text-emerald-600" />}</button></form>
                <Link href={`/dashboard/products?b=${active.id}&edit=${p.id}`} aria-label="edit" className="text-navy-500 hover:text-navy-900"><Pencil className="size-4" /></Link>
                <form action={deleteProduct}><input type="hidden" name="product_id" value={p.id} /><button aria-label="delete" className="text-navy-500 hover:text-red-600"><Trash2 className="size-4" /></button></form>
              </div>
            </Card>
          ))}
        </div>
      </div>
    </div>
  );
}
"@
Write-Utf8 "src/app/(dashboard)/dashboard/products/page.tsx" $page

# ---------- actions ----------
$actions = @'
"use server";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";

async function ownedBusiness(businessId: string) {
  const user = await getCurrentUser();
  if (!user) redirect("/login");
  const supabase = await createClient();
  const { data: b } = await supabase.from("businesses").select("id,slug,owner_id").eq("id", businessId).maybeSingle();
  if (!b || b.owner_id !== user.id) redirect("/dashboard/products");
  return { supabase, b };
}

export async function saveProduct(formData: FormData) {
  const businessId = String(formData.get("business_id") ?? "");
  const { supabase, b } = await ownedBusiness(businessId);
  const productId = String(formData.get("product_id") ?? "");
  const title = String(formData.get("title") ?? "").trim();
  if (!title) redirect(`/dashboard/products?b=${businessId}`);
  const description = String(formData.get("description") ?? "").trim() || null;
  const priceRaw = String(formData.get("price") ?? "").trim();
  const price = priceRaw === "" ? null : Number(priceRaw);
  const currency = String(formData.get("currency") ?? "NGN").toUpperCase();
  const libImg = String(formData.get("library_image") ?? "");
  const urlImg = String(formData.get("image_url") ?? "").trim();
  const image = urlImg || libImg || null;
  const external = String(formData.get("external_link") ?? "").trim() || null;
  const sortRaw = String(formData.get("sort_order") ?? "").trim();
  const sort = sortRaw === "" ? 1 : Number(sortRaw) || 1;
  const isActive = formData.get("is_active") === "on";

  const payload = { title, description, price: price !== null && isFinite(price) && price >= 0 ? price : null, currency_code: currency, image_url: image, external_link: external, sort_order: sort, is_active: isActive };
  if (productId) await supabase.from("products").update(payload).eq("id", productId).eq("business_id", businessId);
  else await supabase.from("products").insert({ ...payload, business_id: businessId });

  revalidatePath(`/${b.slug}`);
  revalidatePath("/dashboard/products");
  redirect(`/dashboard/products?b=${businessId}&saved=1`);
}

export async function toggleProduct(formData: FormData) {
  const productId = String(formData.get("product_id") ?? "");
  const active = String(formData.get("active") ?? "") === "true";
  const supabase = await createClient();
  const user = await getCurrentUser();
  if (!user) redirect("/login");
  const { data: p } = await supabase.from("products").select("id,business_id,business:businesses(owner_id,slug)").eq("id", productId).maybeSingle();
  if (!p || (p as any).business?.owner_id !== user.id) redirect("/dashboard/products");
  await supabase.from("products").update({ is_active: active }).eq("id", productId);
  revalidatePath(`/${(p as any).business.slug}`);
  revalidatePath("/dashboard/products");
  redirect(`/dashboard/products?b=${p.business_id}`);
}

export async function deleteProduct(formData: FormData) {
  const productId = String(formData.get("product_id") ?? "");
  const supabase = await createClient();
  const user = await getCurrentUser();
  if (!user) redirect("/login");
  const { data: p } = await supabase.from("products").select("id,business_id,business:businesses(owner_id,slug)").eq("id", productId).maybeSingle();
  if (!p || (p as any).business?.owner_id !== user.id) redirect("/dashboard/products");
  await supabase.from("products").delete().eq("id", productId);
  revalidatePath(`/${(p as any).business.slug}`);
  revalidatePath("/dashboard/products");
  redirect(`/dashboard/products?b=${p.business_id}`);
}
'@
Write-Utf8 "src/app/(dashboard)/dashboard/products/actions.ts" $actions

Write-Host "`nDONE. No SQL needed. Run: npx tsc --noEmit ; npm run build ; then commit+push." -ForegroundColor Cyan