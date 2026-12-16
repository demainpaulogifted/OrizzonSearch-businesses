import { createClient } from '@/lib/supabase/server';
import Link from 'next/link';
import { Building2 } from 'lucide-react';
import { ApproveButton, RejectButton, SuspendButton } from './actions-client';

export default async function AdminBusinessesPage() {
  const supabase = await createClient();
  const { data: businesses, error } = await supabase
    .from('businesses')
    .select('id,name,slug,logo_url,owner_id,submission_status,moderation_status,publication_status,rejection_reason,created_at,submitted_at')
    .order('created_at', { ascending: false })
    .limit(100);

  const ownerIds = Array.from(new Set((businesses ?? []).map(b => b.owner_id).filter(Boolean)));
  const { data: profiles } = ownerIds.length
    ? await supabase.from('profiles').select('id,full_name,email').in('id', ownerIds)
    : { data: [] as any[] };
  const profileMap = new Map((profiles ?? []).map(p => [p.id, p]));

  const awaitingReview = businesses?.filter(b => b.submission_status === 'submitted').length ?? 0;

  return (
    <div>
      <div className="mb-8 flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-3xl font-extrabold text-navy-900">Business Management</h1>
          <p className="mt-2 text-sm text-navy-600">
            Review paid submissions, preview business profiles, and manage publication.
          </p>
        </div>
        <div className="rounded-xl border border-line bg-white px-5 py-3">
          <p className="text-xs text-navy-600">Awaiting review</p>
          <p className="text-2xl font-bold text-navy-900">{awaitingReview}</p>
        </div>
      </div>

      {error && (
        <div className="mb-5 rounded-lg border border-red-200 bg-red-50 p-4 text-sm text-red-700">
          Could not load businesses: {error.message}
        </div>
      )}

      <div className="overflow-x-auto rounded-xl border border-line bg-white shadow-sm">
        <table className="w-full min-w-[850px]">
          <thead className="border-b border-line bg-navy-50">
            <tr>
              <th className="p-4 text-left text-sm font-semibold text-navy-700">Business</th>
              <th className="p-4 text-left text-sm font-semibold text-navy-700">Owner</th>
              <th className="p-4 text-left text-sm font-semibold text-navy-700">Payment / Submission</th>
              <th className="p-4 text-left text-sm font-semibold text-navy-700">Moderation</th>
              <th className="p-4 text-right text-sm font-semibold text-navy-700">Actions</th>
            </tr>
          </thead>
          <tbody>
            {businesses?.map(business => {
              const owner = profileMap.get(business.owner_id) as { full_name?: string; email?: string } | undefined;
              const paidSubmission = business.submission_status === 'submitted';

              return (
                <tr key={business.id} className="border-b border-line last:border-0 hover:bg-navy-50">
                  <td className="p-4">
                    <div className="flex items-center gap-3">
                      <div className="grid size-10 shrink-0 place-items-center overflow-hidden rounded-lg bg-primary-100">
                        {business.logo_url
                          ? <img src={business.logo_url} alt="" className="size-10 object-cover" />
                          : <Building2 className="size-5 text-primary-600" />}
                      </div>
                      <div>
                        <p className="font-semibold text-navy-900">{business.name}</p>
                        <p className="text-xs text-navy-500">{business.slug}</p>
                        <Link href={`/biz/${business.slug}`} target="_blank" className="mt-1 inline-block text-xs font-semibold text-primary-600 hover:underline">
                          Preview business profile
                        </Link>
                      </div>
                    </div>
                  </td>
                  <td className="p-4">
                    <p className="text-sm text-navy-900">{owner?.full_name || '—'}</p>
                    <p className="text-xs text-navy-600">{owner?.email || '—'}</p>
                  </td>
                  <td className="p-4">
                    <span className={`rounded-full px-2.5 py-1 text-xs font-semibold ${
                      paidSubmission ? 'bg-green-100 text-green-700' :
                      business.submission_status === 'payment_pending' ? 'bg-amber-100 text-amber-700' :
                      'bg-slate-100 text-slate-700'
                    }`}>
                      {business.submission_status}
                    </span>
                    {business.rejection_reason && (
                      <p className="mt-2 max-w-xs text-xs text-red-600">Rejection: {business.rejection_reason}</p>
                    )}
                  </td>
                  <td className="p-4">
                    <span className="rounded-full bg-slate-100 px-2.5 py-1 text-xs font-semibold text-slate-700">
                      {business.moderation_status}
                    </span>
                  </td>
                  <td className="p-4">
                    <div className="flex justify-end gap-2">
                      {paidSubmission && business.moderation_status === 'pending_review' && (
                        <>
                          <ApproveButton businessId={business.id} />
                          <RejectButton businessId={business.id} />
                        </>
                      )}
                      {business.moderation_status === 'approved' && (
                        <SuspendButton businessId={business.id} />
                      )}
                      {!paidSubmission && business.submission_status !== 'completed' && (
                        <span className="text-xs text-navy-500">Awaiting payment</span>
                      )}
                    </div>
                  </td>
                </tr>
              );
            })}
            {!businesses?.length && !error && (
              <tr>
                <td colSpan={5} className="p-10 text-center text-sm text-navy-500">
                  No businesses have been submitted yet.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
