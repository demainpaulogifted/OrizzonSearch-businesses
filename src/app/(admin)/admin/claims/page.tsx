import Link from "next/link";
import { redirect } from "next/navigation";
import { getCurrentUser, getIsAdmin } from "@/lib/auth/guards";
import { createAdminClient } from "@/lib/supabase/admin";
import { Card, buttonClasses } from "@/components/ui";
import { approveClaim, rejectClaim } from "./actions";

export default async function AdminClaimsPage() {
  const user = await getCurrentUser();
  if (!(await getIsAdmin(user))) redirect("/");
  const admin = createAdminClient();
  const { data } = await admin
    .from("business_claims")
    .select("id,role,contact_name,contact_email,contact_phone,proof,status,created_at,admin_notes,business:businesses(id,name,slug)")
    .order("created_at", { ascending: false }).limit(100);
  const claims = (data ?? []) as any[];
  const pending = claims.filter((c) => c.status === "pending");
  const reviewed = claims.filter((c) => c.status !== "pending");

  return (
    <div className="mx-auto max-w-4xl px-4 py-8">
      <h1 className="text-xl font-extrabold text-navy-900">Business claims</h1>
      <p className="mt-1 text-xs text-navy-600">
        Approving marks a listing as claimed only. Verification and moderation remain separate reviews.
      </p>

      <h2 className="mt-6 mb-3 text-sm font-extrabold text-navy-900">Pending ({pending.length})</h2>
      {pending.length === 0 && <p className="rounded-lg bg-soft p-4 text-sm text-navy-600">No pending claims.</p>}
      <div className="space-y-3">
        {pending.map((c) => (
          <Card key={c.id} className="p-4">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <Link href={`/${c.business?.slug}`} className="text-sm font-bold text-primary-700 hover:underline">{c.business?.name}</Link>
              <span className="text-xs text-navy-500">{new Date(c.created_at).toLocaleDateString()}</span>
            </div>
            <p className="mt-1 text-xs text-navy-600">
              {c.contact_name} - {c.role} - {c.contact_email}{c.contact_phone ? ` - ${c.contact_phone}` : ""}
            </p>
            <p className="mt-2 whitespace-pre-line rounded-lg bg-soft p-3 text-sm text-navy-700">{c.proof}</p>
            <div className="mt-3 flex flex-wrap items-center gap-2">
              <form action={approveClaim}>
                <input type="hidden" name="claim_id" value={c.id} />
                <button className={buttonClasses("primary", "sm")}>Approve claim</button>
              </form>
              <form action={rejectClaim} className="flex items-center gap-2">
                <input type="hidden" name="claim_id" value={c.id} />
                <input name="admin_notes" placeholder="Reason (optional)" className="rounded-lg border border-line px-2 py-1.5 text-xs" />
                <button className={buttonClasses("outlinePrimary", "sm")}>Reject</button>
              </form>
            </div>
          </Card>
        ))}
      </div>

      <h2 className="mt-8 mb-3 text-sm font-extrabold text-navy-900">History ({reviewed.length})</h2>
      <div className="space-y-2">
        {reviewed.map((c) => (
          <Card key={c.id} className="flex flex-wrap items-center justify-between gap-2 p-3 text-xs text-navy-600">
            <span className="font-semibold text-navy-900">{c.business?.name}</span>
            <span>{c.contact_name} - {c.contact_email}</span>
            <span className={c.status === "approved" ? "font-bold text-emerald-700" : "font-bold text-red-600"}>{c.status}</span>
          </Card>
        ))}
      </div>
    </div>
  );
}