import { createClient } from '@/lib/supabase/server';
import { Users } from 'lucide-react';

export default async function AdminUsersPage() {
  const supabase = await createClient();
  const { data: profiles } = await supabase
    .from('profiles').select('*, user_roles(role)')
    .order('created_at', { ascending: false }).limit(100);

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">User Management</h1>
      <div className="bg-white rounded-xl shadow-sm border border-line overflow-hidden">
        <table className="w-full">
          <thead className="bg-navy-50 border-b border-line">
            <tr>
              <th className="text-left p-4 font-semibold text-navy-700">User</th>
              <th className="text-left p-4 font-semibold text-navy-700">Email</th>
              <th className="text-left p-4 font-semibold text-navy-700">Roles</th>
              <th className="text-left p-4 font-semibold text-navy-700">Joined</th>
            </tr>
          </thead>
          <tbody>
            {profiles?.map(profile => {
              const roles = (profile.user_roles as any[]) || [];
              return (
                <tr key={profile.id} className="border-b border-line hover:bg-navy-50">
                  <td className="p-4">
                    <div className="flex items-center gap-3">
                      <div className="size-10 rounded-full bg-primary-100 grid place-items-center">
                        <Users className="size-5 text-primary-600" />
                      </div>
                      <p className="font-semibold text-navy-900">{profile.full_name}</p>
                    </div>
                  </td>
                  <td className="p-4 text-sm text-navy-600">{profile.email}</td>
                  <td className="p-4">
                    <div className="flex gap-1">
                      {roles.length === 0 && <span className="px-2 py-1 bg-gray-100 text-gray-700 rounded text-xs font-semibold">customer</span>}
                      {roles.map(r => <span key={r.role} className="px-2 py-1 bg-primary-100 text-primary-700 rounded text-xs font-semibold">{r.role}</span>)}
                    </div>
                  </td>
                  <td className="p-4 text-sm text-navy-600">{new Date(profile.created_at).toLocaleDateString()}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}
