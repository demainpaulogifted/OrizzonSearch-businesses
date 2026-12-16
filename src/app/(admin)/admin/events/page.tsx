import { createClient } from "@/lib/supabase/server";
import { ApproveEventButton, RejectEventButton } from "./actions-client";

export default async function AdminEventsPage() {
  const db = (await createClient()) as any;
  const { data: events, error } = await db.from("events")
    .select("id,name,slug,venue_name,city,country_code,starts_at,ends_at,moderation_status,rejection_reason,created_at,event_categories(name),business_locations(name,businesses(name))")
    .order("created_at", { ascending: false }).limit(100);
  return <div className="space-y-6">
    <div><h1 className="text-3xl font-extrabold text-navy-900">Event moderation</h1><p className="mt-2 text-sm text-navy-600">Review event submissions and record rejection reasons.</p></div>
    {error && <p className="rounded-lg bg-red-50 p-3 text-sm text-red-700">{error.message}</p>}
    <div className="overflow-x-auto rounded-xl border border-line bg-white"><table className="w-full min-w-[900px]">
      <thead className="bg-navy-50"><tr>{["Event","Host","Date","Status","Review"].map(x => <th key={x} className="p-4 text-left text-sm font-semibold text-navy-700">{x}</th>)}</tr></thead>
      <tbody>{(events ?? []).map((event: any) => { const location = event.business_locations; const business = location?.businesses; return <tr key={event.id} className="border-t border-line">
        <td className="p-4"><p className="font-semibold text-navy-900">{event.name}</p><p className="text-xs text-navy-600">{event.event_categories?.name} Â· {event.venue_name} Â· {[event.city,event.country_code].filter(Boolean).join(", ")}</p>{event.moderation_status === "approved" && <a href={`/event/${event.slug}`} target="_blank" className="text-xs font-semibold text-primary-700">Preview event</a>}{event.rejection_reason && <p className="mt-1 text-xs text-red-600">Reason: {event.rejection_reason}</p>}</td>
        <td className="p-4 text-sm text-navy-800">{business?.name ?? location?.name ?? "â€”"}</td>
        <td className="p-4 text-sm text-navy-700">{new Date(event.starts_at).toLocaleString()}</td>
        <td className="p-4 text-xs font-semibold">{event.moderation_status}</td>
        <td className="p-4">{event.moderation_status === "pending_review" ? <div className="flex gap-2"><ApproveEventButton eventId={event.id} /><RejectEventButton eventId={event.id} /></div> : <span className="text-xs text-navy-500">Reviewed</span>}</td>
      </tr>; })}
      {!events?.length && !error && <tr><td colSpan={5} className="p-10 text-center text-sm text-navy-500">No event submissions found.</td></tr>}</tbody>
    </table></div>
  </div>;
}