import type { Metadata } from "next";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Card, Badge } from "@/components/ui";
import { MediaManager } from "./manager";

export const metadata: Metadata = { title: "Media Manager" };

export default async function MediaPage() {
  const user = await requireUser("/dashboard/media");
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from("businesses").select("id,name").eq("owner_id", user.id);
  const first = businesses?.[0];
  const { data: media } = first
    ? await supabase.from("business_media").select("*").eq("business_id", first.id).order("sort_order")
    : { data: [] };
  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Media Manager</h1>
        <p className="text-sm text-navy-600">Upload, caption and organize photos for your business.</p>
      </div>
      {!first ? (
        <Card className="p-6 text-center text-sm text-navy-600">
          Add a business first to upload media.
        </Card>
      ) : (
        <MediaManager businessId={first.id} businessName={first.name} initial={media ?? []} />
      )}
    </div>
  );
}