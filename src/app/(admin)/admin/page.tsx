import { createClient } from '@/lib/supabase/server';
import { Building2, Calendar, CreditCard, Users, Activity, AlertCircle } from 'lucide-react';

export default async function AdminOverview() {
  const supabase = await createClient();
  const [bizCount, pendingBiz, eventCount, pendingEvents, subsCount, userCount] = await Promise.all([
    supabase.from('businesses').select('*', { count: 'exact', head: true }),
    supabase.from('businesses').select('*', { count: 'exact', head: true }).eq('moderation_status', 'pending_review'),
    supabase.from('events').select('*', { count: 'exact', head: true }),
    supabase.from('events').select('*', { count: 'exact', head: true }).eq('status', 'pending_review'),
    supabase.from('subscriptions').select('*', { count: 'exact', head: true }).eq('status', 'active'),
    supabase.from('profiles').select('*', { count: 'exact', head: true }),
  ]);

  const stats = [
    { label: 'Total Businesses', value: bizCount.count, icon: Building2, color: 'bg-blue-500' },
    { label: 'Pending Businesses', value: pendingBiz.count, icon: AlertCircle, color: 'bg-amber-500' },
    { label: 'Total Events', value: eventCount.count, icon: Calendar, color: 'bg-purple-500' },
    { label: 'Pending Events', value: pendingEvents.count, icon: AlertCircle, color: 'bg-amber-500' },
    { label: 'Active Subscriptions', value: subsCount.count, icon: CreditCard, color: 'bg-green-500' },
    { label: 'Total Users', value: userCount.count, icon: Users, color: 'bg-indigo-500' },
  ];

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Admin Overview</h1>
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        {stats.map(stat => (
          <div key={stat.label} className="bg-white rounded-xl p-6 shadow-sm border border-line">
            <div className={`${stat.color} p-3 rounded-lg inline-block mb-4`}>
              <stat.icon className="size-6 text-white" />
            </div>
            <p className="text-sm text-navy-600 mb-1">{stat.label}</p>
            <p className="text-3xl font-extrabold text-navy-900">{stat.value}</p>
          </div>
        ))}
      </div>
    </div>
  );
}
