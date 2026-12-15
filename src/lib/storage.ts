import { createClient } from "@/lib/supabase/server";

const BUCKET = "business-media";

export type UploadResult = { url: string; path: string };

export async function uploadBusinessMedia(
  ownerId: string,
  businessId: string,
  file: File | Blob,
  fileName: string,
  contentType: string
): Promise<UploadResult> {
  const supabase = await createClient();
  const ext = fileName.split(".").pop()?.replace(/[^a-z0-9]/gi, "") || "bin";
  const safe = fileName.replace(/[^a-zA-Z0-9._-]/g, "_").slice(0, 60);
  const path = `${ownerId}/${businessId}/${Date.now()}_${safe}.${ext}`;
  const { error } = await supabase.storage.from(BUCKET).upload(path, file, {
    contentType,
    cacheControl: "31536000",
    upsert: false,
  });
  if (error) throw new Error(error.message);
  const { data } = supabase.storage.from(BUCKET).getPublicUrl(path);
  return { url: data.publicUrl, path };
}

export async function deleteBusinessMedia(paths: string[]): Promise<void> {
  if (paths.length === 0) return;
  const supabase = await createClient();
  const { error } = await supabase.storage.from(BUCKET).remove(paths);
  if (error) throw new Error(error.message);
}