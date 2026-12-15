import { createClient } from '@/lib/supabase/server';
import { FileText, User } from 'lucide-react';

export default async function AdminAuditLogsPage() {
  const supabase = await createClient();
  const { data: logs } = await supabase
    .from('audit_logs').select('*')
    .order('created_at', { ascending: false }).limit(200);

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Audit Logs</h1>
      <div className="bg-white rounded-xl shadow-sm border border-line overflow-hidden">
        <table className="w-full">
          <thead className="bg-navy-50 border-b border-line">
            <tr>
              <th className="text-left p-4 font-semibold text-navy-700">Action</th>
              <th className="text-left p-4 font-semibold text-navy-700">Actor</th>
              <th className="text-left p-4 font-semibold text-navy-700">Resource</th>
              <th className="text-left p-4 font-semibold text-navy-700">Date</th>
            </tr>
          </thead>
          <tbody>
            {logs?.map(log => (
              <tr key={log.id} className="border-b border-line hover:bg-navy-50">
                <td className="p-4">
                  <span className="px-2 py-1 bg-primary-100 text-primary-700 rounded text-xs font-semibold">{log.action}</span>
                </td>
                <td className="p-4">
                  <div className="flex items-center gap-2">
                    <User className="size-4 text-navy-600" />
                    <span className="text-sm text-navy-900">{log.actor_email}</span>
                  </div>
                </td>
                <td className="p-4">
                  <p className="text-sm text-navy-900">{log.resource_type}</p>
                  <p className="text-xs text-navy-600 font-mono">{log.resource_id?.slice(0, 8)}...</p>
                </td>
                <td className="p-4 text-sm text-navy-600">{new Date(log.created_at).toLocaleString()}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}
