import type { Metadata } from "next";
import { createClient } from "@/lib/supabase/server";
import { LocationActions } from "./location-actions";

export const metadata: Metadata = { title: "Business Listings Management" };

export default async function AdminListingsPage() {
  const supabase = await createClient();
  const db = supabase as any;

  const { data: locations, error } = await db
    .from("business_locations")
    .select(`
      id,name,address_line1,city,state_region,country_code,
      moderation_status,publication_status,created_at,
      business:businesses!inner(id,name,slug,owner_id)
    `)
    .order("created_at", { ascending: false })
    .limit(200);

  const rows = locations ?? [];
  const pending = rows.filter((x: any) => x.moderation_status === "pending_review").length;
  const published = rows.filter((x: any) => x.publication_status === "published").length;
  const suspended = rows.filter((x: any) => x.moderation_status === "suspended").length;

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="text-2xl font-extrabold text-navy-900">Business Listings</h1>
          <p className="mt-1 text-sm text-navy-600">
            Review and manage individual business locations and their publication status.
          </p>
        </div>
        <div className="grid grid-cols-3 gap-2">
          <div className="rounded-xl border border-line bg-white px-4 py-3">
            <p className="text-xs text-navy-500">Pending</p>
            <p className="text-xl font-extrabold text-amber-700">{pending}</p>
          </div>
          <div className="rounded-xl border border-line bg-white px-4 py-3">
            <p className="text-xs text-navy-500">Published</p>
            <p className="text-xl font-extrabold text-green-700">{published}</p>
          </div>
          <div className="rounded-xl border border-line bg-white px-4 py-3">
            <p className="text-xs text-navy-500">Suspended</p>
            <p className="text-xl font-extrabold text-red-700">{suspended}</p>
          </div>
        </div>
      </div>

      {error && (
        <div className="rounded-xl border border-red-200 bg-red-50 p-4 text-sm text-red-700">
          Could not load listings: {error.message}
        </div>
      )}

      <div className="overflow-x-auto rounded-xl border border-line bg-white">
        <table className="w-full min-w-[900px]">
          <thead className="border-b border-line bg-navy-50">
            <tr className="text-left text-xs font-bold uppercase text-navy-600">
              <th className="p-4">Business / Location</th>
              <th className="p-4">Address</th>
              <th className="p-4">Moderation</th>
              <th className="p-4">Publication</th>
              <th className="p-4 text-right">Actions</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((location: any) => {
              const business = Array.isArray(location.business)
                ? location.business[0] : location.business;

              return (
                <tr key={location.id} className="border-b border-line last:border-0">
                  <td className="p-4">
                    <p className="text-sm font-bold text-navy-900">{business?.name || "Business"}</p>
                    <p className="mt-1 text-xs text-navy-600">{location.name}</p>
                    {business?.slug && (
                      <a href={`/biz/${business.slug}`} target="_blank"
                        className="mt-1 inline-block text-xs font-semibold text-primary-700 hover:underline">
                        Preview profile
                      </a>
                    )}
                  </td>
                  <td className="p-4 text-sm text-navy-700">
                    {[location.address_line1, location.city, location.state_region, location.country_code]
                      .filter(Boolean).join(", ") || "—"}
                  </td>
                  <td className="p-4">
                    <span className="rounded-full bg-slate-100 px-2.5 py-1 text-xs font-semibold capitalize text-slate-700">
                      {(location.moderation_status || "unknown").replaceAll("_", " ")}
                    </span>
                  </td>
                  <td className="p-4">
                    <span className="rounded-full bg-slate-100 px-2.5 py-1 text-xs font-semibold capitalize text-slate-700">
                      {(location.publication_status || "unknown").replaceAll("_", " ")}
                    </span>
                  </td>
                  <td className="p-4">
                    <LocationActions locationId={location.id} status={location.moderation_status} />
                  </td>
                </tr>
              );
            })}
            {rows.length === 0 && !error && (
              <tr><td colSpan={5} className="p-10 text-center text-sm text-navy-500">
                No business locations found.
              </td></tr>
            )}
          </tbody>
        </table>
      </div>
      <p className="text-xs text-navy-500">Showing the latest 200 locations. Business-level paid submission approval remains available under Business Management.</p>
    </div>
  );
}
