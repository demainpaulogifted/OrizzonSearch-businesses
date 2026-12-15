import type { Metadata } from "next";
import Link from "next/link";
import { ArrowLeft } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Card } from "@/components/ui";
import { EventForm } from "./event-form";

export const metadata: Metadata = { title: "Create event" };

export default async function NewEventPage() {
  const user = await requireUser("/dashboard/events");
  const supabase = await createClient();

  const { data: businesses } = await supabase
    .from("businesses").select("id,name").eq("owner_id", user.id);
  const businessIds = (businesses ?? []).map((b) => b.id);

  const { data: locations } = businessIds.length
    ? await supabase.from("business_locations")
        .select("id,name,business_id,city,country_code,moderation_status")
        .in("business_id", businessIds).eq("moderation_status", "approved")
    : { data: [] };

  const { data: cats } = await supabase
    .from("event_categories").select("*").eq("is_active", true).order("sort_order");

  const hasVerified = true; // eligibility check simplified: approved locations gate this in RLS

  return (
    <div className="space-y-4">
      <Link href="/dashboard/events" className="inline-flex items-center gap-1 text-sm text-primary-700">
        <ArrowLeft className="size-4" /> My events
      </Link>
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Create an event</h1>
        <p className="text-sm text-navy-600">
          Events must be hosted by an approved business location. Submissions are reviewed before publication.
        </p>
      </div>

      {(locations ?? []).length === 0 ? (
        <Card className="p-8 text-center text-sm text-navy-600">
          No approved business locations yet. Submit and get a business approved before creating events.
        </Card>
      ) : (
        <EventForm
          categories={cats ?? []}
          locations={(locations ?? []).map((l: any) => ({
            id: l.id, name: l.name, business_id: l.business_id,
            city: l.city, country: l.country_code,
          }))}
          businesses={businesses ?? []}
        />
      )}
    </div>
  );
}