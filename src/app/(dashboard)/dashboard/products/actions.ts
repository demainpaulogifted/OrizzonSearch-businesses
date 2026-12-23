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