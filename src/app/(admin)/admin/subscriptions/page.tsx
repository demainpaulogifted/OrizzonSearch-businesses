import { createClient } from '@/lib/supabase/server';

export default async function AdminSubscriptionsPage() {
  const supabase = await createClient();
  const { data: subs } = await supabase
    .from('subscriptions').select('*, businesses(name), business_plans(name), profiles(full_name, email)')
    .order('created_at', { ascending: false }).limit(100);

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Subscription Management</h1>
      <div className="bg-white rounded-xl shadow-sm border border-line overflow-hidden">
        <table className="w-full">
          <thead className="bg-navy-50 border-b border-line">
            <tr>
              <th className="text-left p-4 font-semibold text-navy-700">Business</th>
              <th className="text-left p-4 font-semibold text-navy-700">Owner</th>
              <th className="text-left p-4 font-semibold text-navy-700">Plan</th>
              <th className="text-left p-4 font-semibold text-navy-700">Status</th>
              <th className="text-left p-4 font-semibold text-navy-700">Expires</th>
            </tr>
          </thead>
          <tbody>
            {subs?.map(sub => {
              const business = sub.businesses as any;
              const plan = sub.business_plans as any;
              const owner = sub.profiles as any;
              return (
                <tr key={sub.id} className="border-b border-line hover:bg-navy-50">
                  <td className="p-4 font-semibold text-navy-900">{business?.name}</td>
                  <td className="p-4">
                    <p className="text-sm text-navy-900">{owner?.full_name}</p>
                    <p className="text-xs text-navy-600">{owner?.email}</p>
                  </td>
                  <td className="p-4">
                    <span className="px-2 py-1 bg-primary-100 text-primary-700 rounded text-xs font-semibold">{plan?.name}</span>
                  </td>
                  <td className="p-4">
                    <span className="px-2 py-1 rounded text-xs font-semibold">{sub.status}</span>
                  </td>
                  <td className="p-4 text-sm text-navy-600">{new Date(sub.ends_at).toLocaleDateString()}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}
