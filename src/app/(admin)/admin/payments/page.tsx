import { createClient } from '@/lib/supabase/server';
import { Check, X, Clock } from 'lucide-react';

export default async function AdminPaymentsPage() {
  const supabase = await createClient();
  const { data: txns } = await supabase
    .from('transactions').select('*, businesses(name), profiles(full_name, email)')
    .order('created_at', { ascending: false }).limit(100);

  const totalRevenue = txns?.filter(t => t.status === 'successful').reduce((sum, t) => sum + Number(t.amount), 0) || 0;

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Payment Management</h1>
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
        <div className="bg-white rounded-xl p-6 shadow-sm border border-line">
          <p className="text-sm text-navy-600 mb-1">Total Revenue</p>
          <p className="text-3xl font-extrabold text-navy-900">Ã¢â€šÂ¦{totalRevenue.toLocaleString()}</p>
        </div>
        <div className="bg-white rounded-xl p-6 shadow-sm border border-line">
          <p className="text-sm text-navy-600 mb-1">Successful</p>
          <p className="text-3xl font-extrabold text-green-600">{txns?.filter(t => t.status === 'successful').length}</p>
        </div>
        <div className="bg-white rounded-xl p-6 shadow-sm border border-line">
          <p className="text-sm text-navy-600 mb-1">Failed</p>
          <p className="text-3xl font-extrabold text-red-600">{txns?.filter(t => t.status === 'failed').length}</p>
        </div>
      </div>
      <div className="bg-white rounded-xl shadow-sm border border-line overflow-hidden">
        <table className="w-full">
          <thead className="bg-navy-50 border-b border-line">
            <tr>
              <th className="text-left p-4 font-semibold text-navy-700">Business</th>
              <th className="text-left p-4 font-semibold text-navy-700">Amount</th>
              <th className="text-left p-4 font-semibold text-navy-700">Status</th>
              <th className="text-left p-4 font-semibold text-navy-700">Date</th>
            </tr>
          </thead>
          <tbody>
            {txns?.map(txn => {
              const business = txn.businesses as any;
              return (
                <tr key={txn.id} className="border-b border-line hover:bg-navy-50">
                  <td className="p-4 font-semibold text-navy-900">{business?.name}</td>
                  <td className="p-4">
                    <p className="font-semibold text-navy-900">Ã¢â€šÂ¦{Number(txn.amount).toLocaleString()}</p>
                    <p className="text-xs text-navy-600">{txn.type}</p>
                  </td>
                  <td className="p-4">
                    <span className="px-2 py-1 rounded text-xs font-semibold inline-flex items-center gap-1">
                      {txn.status === 'successful' && <Check className="size-3" />}
                      {txn.status === 'failed' && <X className="size-3" />}
                      {txn.status === 'pending' && <Clock className="size-3" />}
                      {txn.status}
                    </span>
                  </td>
                  <td className="p-4 text-sm text-navy-600">{new Date(txn.created_at).toLocaleDateString()}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}
