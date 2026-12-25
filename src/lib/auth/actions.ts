"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { getSiteUrl } from "@/lib/env";
import { safeNextPath } from "@/lib/utils";
import { loginSchema, signupSchema, profileSchema, type ActionState } from "@/lib/validation";
import { ensureSuperAdmin, isAllowlistedAdmin } from "@/lib/auth/guards";

export async function signIn(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const parsed = loginSchema.safeParse({
    email: formData.get("email"),
    password: formData.get("password"),
  });
  if (!parsed.success) return { ok: false, message: null, error: parsed.error.issues[0].message };

  const supabase = await createClient();
  const { data, error } = await supabase.auth.signInWithPassword(parsed.data);
  if (error) {
    if (/email not confirmed/i.test(error.message) || (error as { code?: string }).code === "email_not_confirmed") {
      redirect(
        `/verify-email?email=${encodeURIComponent(parsed.data.email)}&next=${encodeURIComponent(safeNextPath(formData.get("next")))}`
      );
    }
    return { ok: false, message: null, error: error.message };
  }

  if (data.user && isAllowlistedAdmin(data.user)) await ensureSuperAdmin(data.user);
  redirect(safeNextPath(formData.get("next")));
}

export async function signUp(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const parsed = signupSchema.safeParse({
    fullName: formData.get("fullName"),
    email: formData.get("email"),
    password: formData.get("password"),
  });
  if (!parsed.success) return { ok: false, message: null, error: parsed.error.issues[0].message };

  const supabase = await createClient();
  const { data, error } = await supabase.auth.signUp({
    email: parsed.data.email,
    password: parsed.data.password,
    options: {
      data: { full_name: parsed.data.fullName },
      emailRedirectTo: `${getSiteUrl()}/auth/confirm?next=/account`,
    },
  });
  if (error) return { ok: false, message: null, error: error.message };

  if (data.session) redirect(safeNextPath(formData.get("next")));
  redirect(
    `/verify-email?email=${encodeURIComponent(parsed.data.email)}&next=${encodeURIComponent(safeNextPath(formData.get("next")))}`
  );
}

export async function signOut(): Promise<void> {
  const supabase = await createClient();
  await supabase.auth.signOut();
  redirect("/");
}

export async function updateProfile(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const parsed = profileSchema.safeParse({
    fullName: formData.get("fullName"),
    phone: formData.get("phone"),
  });
  if (!parsed.success) return { ok: false, message: null, error: parsed.error.issues[0].message };

  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();
  if (!user) return { ok: false, message: null, error: "You must be signed in." };

  const { error } = await supabase
    .from("profiles")
    .update({ full_name: parsed.data.fullName, phone: parsed.data.phone || null })
    .eq("id", user.id);
  if (error) return { ok: false, message: null, error: error.message };

  revalidatePath("/account");
  return { ok: true, error: null, message: "Profile updated." };
}