import { createClient } from '@/lib/supabase/server';
import Link from 'next/link';
import { Building2 } from 'lucide-react';
import { ApproveButton, RejectButton, SuspendButton } from './actions-client';

export default async function AdminBusinessesPage() {
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from('businesses').select('*, profiles(full_name, email)')
    .order('created_at', { ascending: false }).limit(100);

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Business Management</h1>
      <div className="bg-white rounded-xl shadow-sm border border-line overflow-hidden">
        <table className="w-full">
          <thead className="bg-navy-50 border-b border-line">
            <tr>
              <th className="text-left p-4 font-semibold text-navy-700">Business</th>
              <th className="text-left p-4 font-semibold text-navy-700">Owner</th>
              <th className="text-left p-4 font-semibold text-navy-700">Status</th>
              <th className="text-right p-4 font-semibold text-navy-700">Actions</th>
            </tr>
          </thead>
          <tbody>
            {businesses?.map(business => {
              const owner = business.profiles as any;
              return (
                <tr key={business.id} className="border-b border-line hover:bg-navy-50">
                  <td className="p-4">
                    <div className="flex items-center gap-3">
                      <div className="size-10 rounded-lg bg-primary-100 grid place-items-center">
                        <Building2 className="size-5 text-primary-600" />
                      </div>
                      <div>
                        <p className="font-semibold text-navy-900">{business.name}</p>
                        <Link href={`/biz/${business.slug}`} className="text-xs text-primary-600 hover:underline">
                          View public page
                        </Link>
                      </div>
                    </div>
                  </td>
                  <td className="p-4">
                    <p className="text-sm text-navy-900">{owner?.full_name}</p>
                    <p className="text-xs text-navy-600">{owner?.email}</p>
                  </td>
                  <td className="p-4">
                    <div className="flex gap-1">
                      <span className="px-2 py-1 rounded text-xs font-semibold">{business.moderation_status}</span>
                    </div>
                  </td>
                  <td className="p-4">
                    <div className="flex gap-2 justify-end">
                      {business.moderation_status === 'pending_review' && (
                        <>
                          <ApproveButton businessId={business.id} />
                          <RejectButton businessId={business.id} />
                        </>
                      )}
                      {business.moderation_status === 'approved' && (
                        <SuspendButton businessId={business.id} />
                      )}
                    </div>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}
