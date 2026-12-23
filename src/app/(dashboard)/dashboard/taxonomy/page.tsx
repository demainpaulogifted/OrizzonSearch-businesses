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