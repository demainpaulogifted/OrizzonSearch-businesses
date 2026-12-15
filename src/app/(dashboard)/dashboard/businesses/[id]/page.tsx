import type { Metadata } from "next";
import { notFound } from "next/navigation";
import Link from "next/link";
import { ArrowLeft, MapPin } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Badge, ButtonLink, Card } from "@/components/ui";

export const metadata: Metadata = { title: "Manage business" };

export default async function ManageBusinessPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const user = await requireUser("/dashboard/businesses");
  const supabase = await createClient();
  const { data: b } = await supabase
    .from("businesses")
    .select("*")
    .eq("id", id)
    .eq("owner_id", user.id)
    .single();

  if (!b) notFound();

  const { data: locations } = await supabase
    .from("business_locations")
    .select("*")
    .eq("business_id", id)
    .order("is_primary", { ascending: false });

  return (
    <div className="space-y-4">
      <Link href="/dashboard/businesses" className="inline-flex items-center gap-1 text-sm text-primary-700">
        <ArrowLeft className="size-4" /> All businesses
      </Link>

      <Card className="p-6">
        <h1 className="text-xl font-extrabold text-navy-900">{b.name}</h1>
        <p className="text-sm text-navy-600">orizzonsearch.com/biz/{b.slug}</p>
        <div className="mt-3 flex flex-wrap gap-1.5">
          <Badge tone={b.moderation_status === "approved" ? "success" : "accent"}>
            {b.moderation_status.replaceAll("_", " ")}
          </Badge>
          <Badge tone={b.verification_status === "verified" ? "brand" : "neutral"}>
            {b.verification_status.replaceAll("_", " ")}
          </Badge>
        </div>

        {b.moderation_status === "rejected" && b.rejection_reason && (
          <div className="mt-4 rounded-lg border border-red-200 bg-red-50 p-4">
            <h2 className="text-sm font-bold text-red-800">Reason for rejection</h2>
            <p className="mt-1 text-sm text-red-700">{b.rejection_reason}</p>
            <p className="mt-2 text-xs text-red-700">
              Review this feedback before submitting a corrected business listing.
            </p>
          </div>
        )}
      </Card>

      <Card className="p-6">
        <h2 className="mb-3 text-sm font-extrabold text-navy-900">Locations</h2>
        <div className="space-y-2">
          {(locations ?? []).map((l) => (
            <div key={l.id} className="flex items-center justify-between gap-3 rounded-lg border border-line p-3">
              <div>
                <p className="text-sm font-bold text-navy-900">{l.name}</p>
                <p className="flex items-center gap-1 text-xs text-navy-600">
                  <MapPin className="size-3" /> {[l.city, l.state_region, l.country_code].filter(Boolean).join(", ")}
                </p>
              </div>
              <Badge tone={l.moderation_status === "approved" ? "success" : "neutral"}>
                {l.moderation_status.replaceAll("_", " ")}
              </Badge>
            </div>
          ))}
        </div>
      </Card>

      <div className="flex flex-wrap gap-2">
        <ButtonLink href="/dashboard/media" size="sm">Manage media</ButtonLink>
        <ButtonLink href="/dashboard/analytics" size="sm">View analytics</ButtonLink>
        <ButtonLink href="/dashboard/promotions" variant="outline" size="sm">Promote (Phase 3)</ButtonLink>
      </div>
    </div>
  );
}