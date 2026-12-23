"use server";

import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";

export async function submitClaim(formData: FormData) {
  const slug = String(formData.get("slug") ?? "");
  const back = `/claim/${slug}`;
  const fail: (msg: string) => never = (msg: string) => redirect(`${back}?error=${encodeURIComponent(msg)}`);

  const user = await getCurrentUser();
  if (!user) redirect(`/login?next=${back}`);

  const role = String(formData.get("role") ?? "");
  const contactName = String(formData.get("contact_name") ?? "").trim();
  const contactEmail = String(formData.get("contact_email") ?? "").trim();
  const contactPhone = String(formData.get("contact_phone") ?? "").trim();
  const proof = String(formData.get("proof") ?? "").trim();

  if (!["owner", "manager", "authorized_rep"].includes(role)) fail("Select your role.");
  if (contactName.length < 2) fail("Enter your full name.");
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(contactEmail)) fail("Enter a valid email.");
  if (proof.length < 30) fail("Please explain how you are connected to this business (at least 30 characters).");

  const supabase = await createClient();
  const { data: b } = await supabase
    .from("businesses").select("id,claim_status")
    .eq("slug", slug).eq("publication_status", "published").eq("moderation_status", "approved")
    .maybeSingle();
  if (!b) fail("Business not found.");
  if (b.claim_status === "claimed" || b.claim_status === "verified") fail("This listing has already been claimed.");

  const { data: existing } = await supabase
    .from("business_claims").select("id,status,created_at,reviewed_at")
    .eq("business_id", b.id).eq("claimant_id", user.id)
    .order("created_at", { ascending: false }).limit(1);
  const latest = ((existing ?? []) as any[])[0];
  if (latest?.status === "pending") fail("You already have a claim under review for this business.");
  if (latest?.status === "rejected" && latest.reviewed_at &&
      Date.now() - new Date(latest.reviewed_at).getTime() < 30 * 24 * 60 * 60 * 1000) {
    fail("Your previous claim was declined. You can try again after 30 days.");
  }

  const { error } = await supabase.from("business_claims").insert({
    business_id: b.id, claimant_id: user.id, role,
    contact_name: contactName, contact_email: contactEmail,
    contact_phone: contactPhone || null, proof,
  });
  if (error) fail("Could not submit your claim. Please try again.");

  revalidatePath(back);
  redirect(`${back}?submitted=1`);
}