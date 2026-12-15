import type { Metadata } from "next";
import { requireUser } from "@/lib/auth/guards";
import { createClient } from "@/lib/supabase/server";
import { ensureDraft, loadDraft } from "@/lib/business/actions";
import { SubmissionWizard } from "@/components/business/wizard/wizard";
import { redirect } from "next/navigation";

export const metadata: Metadata = { title: "Add a business" };

export default async function NewBusinessPage({ searchParams }: { searchParams: Promise<{ draft?: string }> }) {
  const user = await requireUser("/dashboard/businesses/new");
  const supabase = await createClient();
  const { data: cats } = await supabase
    .from("business_categories").select("id,name").eq("is_active", true).order("sort_order");

  const { draft } = await searchParams;
  const draftId = await ensureDraft(draft ?? null);
  const initial = await loadDraft(draftId);

  return (
    <div className="space-y-3">
      <div>
        <h1 className="text-xl font-extrabold text-navy-900">Add a business</h1>
        <p className="text-sm text-navy-600">
          Step-by-step submission. Draft saves automatically â€” you can close and return anytime.
        </p>
      </div>
      <SubmissionWizard
        draftId={draftId}
        categories={(cats ?? []).map((c) => ({ id: c.id, name: c.name }))}
        initialPayload={initial ? (() => { try { return JSON.parse(initial as string); } catch { return null; } })() : null}
        onSuccess={(slug) => redirect(`/biz/${slug}?pending=1`)}
      />
    </div>
  );
}