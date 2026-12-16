import type { Metadata } from "next";
import Link from "next/link";
import { Calendar, PlusCircle } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Badge, ButtonLink, Card } from "@/components/ui";

export const metadata: Metadata = { title: "My Events" };

export default async function EventsPage() {
  const user = await requireUser("/dashboard/events");
  const supabase = await createClient();
  const { data: events } = await supabase
    .from("events")
    .select("id, slug, name, starts_at, ends_at, moderation_status, rejection_reason, event_categories(name)")
    .eq("organizer_id", user.id)
    .order("created_at", { ascending: false });

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold text-navy-900">My Events</h1>
          <p className="text-sm text-navy-600">{events?.length ?? 0} event{(events?.length ?? 0) === 1 ? "" : "s"}</p>
        </div>
        <ButtonLink href="/dashboard/events/new"><PlusCircle className="size-4" /> Create event</ButtonLink>
      </div>

      {(!events || events.length === 0) && (
        <Card className="p-10 text-center">
          <Calendar className="mx-auto mb-2 size-8 text-primary-600" />
          <p className="text-lg font-bold text-navy-900">No events yet</p>
          <p className="mt-1 text-sm text-navy-600">
            Create events hosted by your approved business locations.
          </p>
          <ButtonLink href="/dashboard/events/new" className="mt-4 inline-flex">Create first event</ButtonLink>
        </Card>
      )}

      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {(events ?? []).map((e: any) => {
          const startsAt = new Date(e.starts_at);
          const isPast = startsAt < new Date();
          return (
            <Card key={e.id} className="p-4">
              <div className="flex items-start justify-between gap-3">
                <div className="min-w-0">
                  <p className="line-clamp-2 text-base font-extrabold text-navy-900">{e.name}</p>
                  <p className="text-xs text-navy-600">{e.event_categories?.name}</p>
                </div>
                <Badge tone={e.moderation_status === "approved" ? "success" : e.moderation_status === "rejected" ? "danger" : "accent"}>
                  {e.moderation_status.replaceAll("_"," ")}
                </Badge>
              </div>
              {e.moderation_status === "rejected" && e.rejection_reason && <p className="mt-3 rounded-lg bg-red-50 p-3 text-xs text-red-700">Reason: {e.rejection_reason}</p>}
              <p className="mt-2 text-xs text-navy-600">
                {startsAt.toLocaleDateString()} at {startsAt.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}
                {isPast && " (past)"}
              </p>
              {e.moderation_status === "approved" && (
                <Link href={`/event/${e.slug}`} className="mt-3 inline-flex text-xs font-semibold text-primary-700">
                  View public page â†’
                </Link>
              )}
            </Card>
          );
        })}
      </div>
    </div>
  );
}