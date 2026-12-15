import "server-only";
import { createClient as createSupabaseClient } from "@supabase/supabase-js";
import { serviceEnv } from "@/lib/env";

export function createAdminClient() {
  const { url, key } = serviceEnv();
  return createSupabaseClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}