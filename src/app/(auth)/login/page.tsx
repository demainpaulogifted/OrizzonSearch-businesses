import type { Metadata } from "next";
import { safeNextPath } from "@/lib/utils";
import { isSupabaseConfigured } from "@/lib/env";
import { AuthForm } from "../auth-form";

export const metadata: Metadata = { title: "Sign in", robots: { index: false, follow: true } };

export default async function LoginPage({ searchParams }: { searchParams: Promise<{ next?: string }> }) {
  const { next } = await searchParams;
  return (
    <div className="mx-auto max-w-md px-4 py-10">
      {!isSupabaseConfigured() && (
        <p role="alert" className="mb-4 rounded-lg bg-accent-400/15 p-3 text-sm text-navy-700">
          Supabase is not configured yet. Fill in <code>.env.local</code> and restart the dev server.
        </p>
      )}
      <AuthForm mode="login" next={safeNextPath(next)} />
    </div>
  );
}