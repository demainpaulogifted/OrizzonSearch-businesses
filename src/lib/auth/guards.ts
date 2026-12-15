import "server-only";
import { notFound, redirect } from "next/navigation";
import type { User } from "@supabase/supabase-js";
import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { isSupabaseConfigured } from "@/lib/env";
import { ADMIN_ROLES } from "@/types/database";

export function getAdminEmails(): string[] {
  return (process.env.ADMIN_EMAILS ?? "")
    .split(",")
    .map((e) => e.trim().toLowerCase())
    .filter(Boolean);
}

export function isAllowlistedAdmin(user: User | null): boolean {
  return Boolean(
    user?.email &&
      user.email_confirmed_at &&
      getAdminEmails().includes(user.email.toLowerCase())
  );
}

export async function getCurrentUser(): Promise<User | null> {
  if (!isSupabaseConfigured()) return null;
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();
  return user;
}

export async function ensureSuperAdmin(user: User): Promise<void> {
  if (!isAllowlistedAdmin(user)) return;
  if (!process.env.SUPABASE_SERVICE_ROLE_KEY && !process.env.SUPABASE_SECRET_KEY) {
    console.warn('[auth] SUPABASE_SERVICE_ROLE_KEY not set - super_admin role sync skipped.');
    return;
  }
  const admin = createAdminClient();
  await admin
    .from("user_roles")
    .upsert({ user_id: user.id, role: "super_admin" }, { onConflict: "user_id,role", ignoreDuplicates: true });
}

export async function getIsAdmin(user: User | null): Promise<boolean> {
  if (!user) return false;
  if (isAllowlistedAdmin(user)) return true;
  const supabase = await createClient();
  const { data } = await supabase.from("user_roles").select("role").eq("user_id", user.id);
  return Boolean(data?.some((r) => ADMIN_ROLES.includes(r.role)));
}

export async function requireUser(next = "/account"): Promise<User> {
  const user = await getCurrentUser();
  if (!user) redirect(`/login?next=${encodeURIComponent(next)}`);
  return user;
}

export async function requireAdmin(): Promise<User> {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=%2Fadmin");
  if (isAllowlistedAdmin(user)) {
    await ensureSuperAdmin(user);
    return user;
  }
  const supabase = await createClient();
  const { data } = await supabase.from("user_roles").select("role").eq("user_id", user.id);
  if (data?.some((r) => ADMIN_ROLES.includes(r.role))) return user;
  notFound();
}

export async function requirePermission(permissionKey: string): Promise<User> {
  const user = await requireAdmin();
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("has_permission", { check_key: permissionKey });
  if (error || data !== true) notFound();
  return user;
}