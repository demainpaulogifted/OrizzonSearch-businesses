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