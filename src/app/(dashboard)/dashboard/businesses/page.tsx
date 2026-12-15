import type { Metadata } from "next";
import Link from "next/link";
import { ExternalLink, PlusCircle, Trophy, Zap } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { Badge, ButtonLink, Card } from "@/components/ui";

export const metadata: Metadata = { title: "My Businesses" };

export default async function MyBusinessesPage() {
  const user = await requireUser("/dashboard/businesses");
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from("businesses")
    .select(`
      id, name, slug, verification_status, moderation_status, publication_status, created_at, logo_url,
      locations:business_locations(
        id, name, city, country_code, moderation_status,
        subscription_locations(
          subscription_id,
          subscriptions(status, business_plans(tier, name, currency_code, price_amount))
        )
      )
    `)
    .eq("owner_id", user.id)
    .order("created_at", { ascending: false });

  const { data: plans } = await supabase
    .from("business_plans").select("*").eq("country_code", "NG").eq("is_active", true).order("price_amount");

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold text-navy-900">My Businesses</h1>
          <p className="text-sm text-navy-600">{businesses?.length ?? 0} business{(businesses?.length ?? 0) === 1 ? "" : "es"}</p>
        </div>
        <ButtonLink href="/dashboard/businesses/new"><PlusCircle className="size-4" /> Add a business</ButtonLink>
      </div>

      {plans && plans.length > 0 && (
        <Card className="p-4">
          <p className="mb-3 text-sm font-extrabold text-navy-900">Available plans (Nigeria)</p>
          <div className="grid gap-3 md:grid-cols-5">
            {plans.map((p) => (
              <div key={p.id} className="rounded-lg border border-line bg-soft p-3">
                <p className="text-sm font-bold text-navy-900">{p.name}</p>
                <p className="text-xs text-navy-600">â‚¦{Number(p.price_amount).toLocaleString()}{p.duration_days > 0 ? ` / year` : " (one-off)"}</p>
                <p className="mt-1 text-[11px] text-navy-600">{p.location_capacity} location{p.location_capacity === 1 ? "" : "s"}</p>
              </div>
            ))}
          </div>
        </Card>
      )}

      {(!businesses || businesses.length === 0) && (
        <Card className="p-10 text-center">
          <p className="text-lg font-bold text-navy-900">No businesses yet</p>
          <p className="mt-1 text-sm text-navy-600">Submit your first business to appear on OrizzonSearch Business.</p>
          <ButtonLink href="/dashboard/businesses/new" className="mt-4 inline-flex">Get started</ButtonLink>
        </Card>
      )}

      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {(businesses ?? []).map((b: any) => {
          const locs = (b.locations ?? []) as any[];
          const published = b.publication_status === "published" && b.moderation_status === "approved";
          const activePlans = new Map<string, any>();
          locs.forEach((l: any) => (l.subscription_locations ?? []).forEach((sl: any) => {
            if (sl.subscriptions && ["active","trial"].includes(sl.subscriptions.status)) activePlans.set(l.id, sl.subscriptions);
          }));
          return (
            <Card key={b.id} className="overflow-hidden">
              <div className="flex items-start gap-3 p-4">
                <div className="grid size-14 shrink-0 place-items-center rounded-lg bg-primary-50 text-primary-700">
                  {b.logo_url ? <img src={b.logo_url} alt="" className="size-14 rounded-lg object-cover" />
                    : <span className="text-lg font-bold">{b.name.charAt(0)}</span>}
                </div>
                <div className="min-w-0 flex-1">
                  <p className="line-clamp-1 text-base font-extrabold text-navy-900">{b.name}</p>
                  <p className="text-xs text-navy-600">{locs.length} location{locs.length === 1 ? "" : "s"}</p>
                  <div className="mt-2 flex flex-wrap gap-1">
                    <Badge tone={b.moderation_status === "approved" ? "success" : "accent"}>
                      {b.moderation_status.replaceAll("_", " ")}
                    </Badge>
                    <Badge tone={b.verification_status === "verified" ? "brand" : "neutral"}>
                      {b.verification_status.replaceAll("_", " ")}
                    </Badge>
                    <Badge tone={published ? "success" : "neutral"}>{published ? "live" : "not published"}</Badge>
                  </div>
                </div>
              </div>
              <div className="border-t border-line px-4 py-2 text-[11px] text-navy-600">
                {activePlans.size > 0 && (
                  <p className="flex items-center gap-1">
                    <Trophy className="size-3 text-brand-600" />
                    {activePlans.size} location{activePlans.size === 1 ? "" : "s"} on paid plan
                  </p>
                )}
              </div>
              <div className="flex gap-2 border-t border-line p-3">
                <ButtonLink href={`/dashboard/businesses/${b.id}`} variant="outline" size="sm" className="flex-1">Manage</ButtonLink>
                <ButtonLink href={`/dashboard/businesses/${b.id}/plans`} size="sm">
                  <Zap className="size-4" /> Plans
                </ButtonLink>
                {published && (
                  <Link href={`/biz/${b.slug}`} className="inline-flex items-center justify-center gap-1 rounded-lg border border-line bg-white px-3 text-xs font-semibold text-navy-900 hover:bg-soft">
                    <ExternalLink className="size-4" />
                  </Link>
                )}
              </div>
            </Card>
          );
        })}
      </div>
    </div>
  );
}