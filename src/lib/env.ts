import "server-only";

export function isSupabaseConfigured(): boolean {
  return Boolean(
    process.env.NEXT_PUBLIC_SUPABASE_URL &&
      (process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY ||
        process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY)
  );
}

export function supabaseEnv() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key =
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY ??
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !key) {
    throw new Error(
      "Supabase is not configured. Copy .env.example to .env.local and set NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY."
    );
  }
  return { url, key };
}

export function serviceEnv() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key =
    process.env.SUPABASE_SERVICE_ROLE_KEY ?? process.env.SUPABASE_SECRET_KEY;
  if (!url || !key) {
    throw new Error(
      "Missing server-side Supabase credentials (SUPABASE_SERVICE_ROLE_KEY or SUPABASE_SECRET_KEY)."
    );
  }
  return { url, key };
}

export function getSiteUrl(): string {
  const candidates = [
    // Canonical production domain - fixes GSC "URL not allowed" sitemap errors
    process.env.VERCEL_ENV === "production" ? "https://orizzonsearch.com" : undefined,
    process.env.NEXT_PUBLIC_SITE_URL,
    process.env.NEXT_PUBLIC_APP_URL,
    process.env.VERCEL_URL ? `https://${process.env.VERCEL_URL}` : undefined,
    process.env.VERCEL_PROJECT_PRODUCTION_URL ? `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}` : undefined,
  ].filter((v): v is string => typeof v === "string" && v.trim().length > 0);
  const raw = candidates[0] ?? "http://localhost:3000";
  const trimmed = raw.replace(/^\/+|\/+$/g, "");
  if (!trimmed) return "http://localhost:3000";
  const withScheme = /^https?:\/\//i.test(trimmed) ? trimmed : `https://${trimmed}`;
  // Last-resort validation so a bad value can never crash the build.
  try {
    new URL(withScheme);
    return withScheme;
  } catch {
    return "http://localhost:3000";
  }
}