import { createClient } from '@/lib/supabase/server';
import { Activity, TrendingUp, Users, Building2 } from 'lucide-react';

export default async function AdminAnalyticsPage() {
  const supabase = await createClient();
  const thirtyDaysAgo = new Date();
  thirtyDaysAgo.setDate(thirtyDaysAgo.getDate() - 30);

  const [newBiz, newUsers, newEvents, views] = await Promise.all([
    supabase.from('businesses').select('*', { count: 'exact', head: true }).gte('created_at', thirtyDaysAgo.toISOString()),
    supabase.from('profiles').select('*', { count: 'exact', head: true }).gte('created_at', thirtyDaysAgo.toISOString()),
    supabase.from('events').select('*', { count: 'exact', head: true }).gte('created_at', thirtyDaysAgo.toISOString()),
    supabase.from('profile_views').select('*').gte('created_at', thirtyDaysAgo.toISOString())
  ]);

  const stats = [
    { label: 'New Businesses (30d)', value: newBiz.count, icon: Building2, color: 'bg-blue-500' },
    { label: 'New Users (30d)', value: newUsers.count, icon: Users, color: 'bg-green-500' },
    { label: 'New Events (30d)', value: newEvents.count, icon: Activity, color: 'bg-purple-500' },
    { label: 'Profile Views (30d)', value: views.data?.length || 0, icon: TrendingUp, color: 'bg-pink-500' },
  ];

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Platform Analytics</h1>
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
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
