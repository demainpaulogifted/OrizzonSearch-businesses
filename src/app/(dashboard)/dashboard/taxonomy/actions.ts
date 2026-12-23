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