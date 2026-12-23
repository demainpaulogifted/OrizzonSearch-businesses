import Link from "next/link";
import { redirect } from "next/navigation";
import { Eye, MousePointerClick, Store, Star, Plus, Map as MapIcon, BadgeCheck } from "lucide-react";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth/guards";
import { Card, buttonClasses, Badge, SectionHeader } from "@/components/ui";

export default async function DashboardOverview() {
  const user = await getCurrentUser();
  if (!user) redirect("/login?next=/dashboard");
  const supabase = await createClient();

  const { data: biz } = await supabase
    .from("businesses").select("id,name,slug,claim_status,verification_status,publication_status,moderation_status,created_at")
    .eq("owner_id", user.id).order("created_at", { ascending: false });
  const businesses = (biz ?? []) as any[];
  const ids = businesses.map((b) => b.id);

  let views = 0, clicks = 0;
  if (ids.length) {
    const { data: ev } = await supabase.from("profile_events").select("event_type").in("business_id", ids);
    for (const e of (ev ?? []) as any[]) { if (e.event_type === "view") views++; else clicks++; }
  }
  const { data: rev } = ids.length
    ? await supabase.from("reviews").select("id,rating,title,body,created_at,business:businesses(name)").in("business_id", ids).eq("moderation_status", "approved").order("created_at", { ascending: false }).limit(5)
    : { data: [] as any[] };
  const reviews = (rev ?? []) as any[];

  const stats = [
    { label: "Profile views", value: views, icon: Eye },
    { label: "Action clicks", value: clicks, icon: MousePointerClick },
    { label: "Listings", value: businesses.length, icon: Store },
    { label: "Reviews", value: reviews.length, icon: Star },
  ];

  return (
    <div className="mx-auto max-w-6xl px-4 py-8">
      <SectionHeader title="Workspace Overview" subtitle="Your listings, performance and quick actions." />
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        {stats.map((s) => (
          <Card key={s.label} className="p-4">
            <s.icon className="size-4 text-primary-600" />
            <p className="mt-2 text-2xl font-extrabold tabular-nums text-navy-900">{s.value}</p>
            <p className="text-xs text-navy-600">{s.label}</p>
          </Card>
        ))}
      </div>

      <div className="mt-6 flex flex-wrap gap-2">
        <Link href="/dashboard/businesses" className={buttonClasses("primary", "md")}><Plus className="size-4" /> Manage businesses</Link>
        <Link href="/map" className={buttonClasses("outline", "md")}><MapIcon className="size-4" /> Explore map</Link>
      </div>

      <h2 className="mt-8 mb-3 text-sm font-extrabold text-navy-900">Your listings</h2>
      {!businesses.length && (
        <Card className="p-6 text-sm text-navy-600">You have no listings yet. <Link href="/dashboard/businesses" className="font-semibold text-primary-700 underline">Add your first business</Link>.</Card>
      )}
      <div className="space-y-2">
        {businesses.map((b) => (
          <Card key={b.id} className="flex flex-wrap items-center justify-between gap-2 p-4">
            <div>
              <p className="text-sm font-bold text-navy-900">{b.name}</p>
              <div className="mt-1 flex flex-wrap gap-1">
                <Badge tone={b.publication_status === "published" ? "success" : "neutral"}>{b.publication_status}</Badge>
                <Badge tone={b.moderation_status === "approved" ? "success" : "accent"}>{b.moderation_status}</Badge>
                {b.claim_status === "claimed" && <Badge tone="primary"><BadgeCheck className="size-3" /> claimed</Badge>}
              </div>
            </div>
            <div className="flex gap-2">
              <Link href={`/${b.slug}`} className={buttonClasses("outline", "sm")}>View public</Link>
              <Link href="/dashboard/businesses" className={buttonClasses("outlinePrimary", "sm")}>Edit</Link>
            </div>
          </Card>
        ))}
      </div>

      <h2 className="mt-8 mb-3 text-sm font-extrabold text-navy-900">Recent reviews</h2>
      {!reviews.length && <p className="rounded-lg bg-soft p-4 text-sm text-navy-600">No reviews yet.</p>}
      <div className="space-y-2">
        {reviews.map((r) => (
          <Card key={r.id} className="p-4">
            <p className="text-xs font-semibold text-navy-500">{r.business?.name}</p>
            <p className="mt-1 text-sm font-bold text-navy-900">{r.title ?? "Review"} - {r.rating}/5</p>
            <p className="mt-1 line-clamp-2 text-sm text-navy-700">{r.body}</p>
          </Card>
        ))}
      </div>
    </div>
  );
}