import type { Metadata } from "next";
import Link from "next/link";
import { PlusCircle, ExternalLink } from "lucide-react";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { ButtonLink, Card, Badge } from "@/components/ui";

export const metadata: Metadata = { title: "My Businesses" };

export default async function MyBusinessesPage() {
  const user = await requireUser("/dashboard/businesses");
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from("businesses")
    .select("id,name,slug,verification_status,moderation_status,publication_status,created_at,logo_url,rejection_reason")
    .eq("owner_id", user.id)
    .order("created_at", { ascending: false });

  const { data: locations } = await supabase
    .from("business_locations")
    .select("id,business_id,city,country_code");

  const locsByBiz = new Map<string, number>();
  (locations ?? []).forEach((l) => {
    locsByBiz.set(l.business_id, (locsByBiz.get(l.business_id) ?? 0) + 1);
  });

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-xl font-extrabold text-navy-900">My Businesses</h1>
          <p className="text-sm text-navy-600">
            {businesses?.length ?? 0} business{(businesses?.length ?? 0) === 1 ? "" : "es"}
          </p>
        </div>
        <ButtonLink href="/dashboard/businesses/new">
          <PlusCircle className="size-4" /> Add a business
        </ButtonLink>
      </div>

      {(!businesses || businesses.length === 0) && (
        <Card className="p-10 text-center">
          <p className="text-lg font-bold text-navy-900">No businesses yet</p>
          <p className="mt-1 text-sm text-navy-600">
            Submit your first business to appear on OrizzonSearch Business.
          </p>
          <ButtonLink href="/dashboard/businesses/new" className="mt-4 inline-flex">Get started</ButtonLink>
        </Card>
      )}

      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {(businesses ?? []).map((b) => {
          const published = b.publication_status === "published" && b.moderation_status === "approved";
          return (
            <Card key={b.id} className="overflow-hidden">
              <div className="flex items-start gap-3 p-4">
                <div className="grid size-14 shrink-0 place-items-center rounded-lg bg-primary-50 text-primary-700">
                  {b.logo_url ? (
                    <img src={b.logo_url} alt="" className="size-14 rounded-lg object-cover" />
                  ) : (
                    <span className="text-lg font-bold">{b.name.charAt(0)}</span>
                  )}
                </div>
                <div className="min-w-0 flex-1">
                  <p className="line-clamp-1 text-base font-extrabold text-navy-900">{b.name}</p>
                  <p className="text-xs text-navy-600">
                    {locsByBiz.get(b.id) ?? 0} location{(locsByBiz.get(b.id) ?? 0) === 1 ? "" : "s"}
                  </p>
                  <div className="mt-2 flex flex-wrap gap-1">
                    <Badge tone={b.moderation_status === "approved" ? "success" : "accent"}>
                      {b.moderation_status.replaceAll("_", " ")}
                    </Badge>
                    <Badge tone={b.verification_status === "verified" ? "brand" : "neutral"}>
                      {b.verification_status.replaceAll("_", " ")}
                    </Badge>
                    <Badge tone={published ? "success" : "neutral"}>
                      {published ? "live" : "not published"}
                    </Badge>
                  </div>
                  {b.moderation_status === "rejected" && b.rejection_reason && (
                    <div className="mt-3 rounded-lg border border-red-200 bg-red-50 p-3">
                      <p className="text-xs font-bold text-red-800">Reason for rejection</p>
                      <p className="mt-1 text-sm text-red-700">{b.rejection_reason}</p>
                    </div>
                  )}
                </div>
              </div>
              <div className="flex gap-2 border-t border-line p-3">
                <ButtonLink href={`/dashboard/businesses/${b.id}`} variant="outline" size="sm" className="flex-1">
                  Manage
                </ButtonLink>
                {published && (
                  <Link href={`/biz/${b.slug}`} className={buttonClassesSmOutline()}>
                    <ExternalLink className="size-4" /> View live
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

function buttonClassesSmOutline() {
  return "inline-flex items-center justify-center gap-1 rounded-lg border border-line bg-white px-3 text-xs font-semibold text-navy-900 hover:bg-soft";
}