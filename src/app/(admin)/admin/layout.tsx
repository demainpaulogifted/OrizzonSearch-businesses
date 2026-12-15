import { createClient } from '@/lib/supabase/server';
import { requireAdmin } from '@/lib/auth/guards';
import Link from 'next/link';
import { Shield, Building2, Calendar, CreditCard, Users, Settings, Activity, FileText, Tags, Wallet } from 'lucide-react';

export default async function AdminLayout({ children }: { children: React.ReactNode }) {
  const user = await requireAdmin();
  const supabase = await createClient();
  const { data: userRoles } = await supabase.from('user_roles').select('role').eq('user_id', user.id);
  const roles = userRoles?.map(r => r.role) || [];
  const displayRoles = roles.length ? roles : ['super_admin'];

  const navItems = [
    { href: '/admin', label: 'Overview', icon: Shield },
    { href: '/admin/businesses', label: 'Businesses', icon: Building2 },
    { href: '/admin/pricing', label: 'Listing Fees', icon: Tags },
    { href: '/admin/payment-settings', label: 'Payment Settings', icon: Wallet },
    { href: '/admin/events', label: 'Events', icon: Calendar },
    { href: '/admin/subscriptions', label: 'Subscriptions', icon: CreditCard },
    { href: '/admin/payments', label: 'Payments', icon: CreditCard },
    { href: '/admin/users', label: 'Users', icon: Users },
    { href: '/admin/analytics', label: 'Analytics', icon: Activity },
    { href: '/admin/audit-logs', label: 'Audit Logs', icon: FileText },
    { href: '/admin/settings', label: 'Settings', icon: Settings },
  ];

  return (
    <div className="min-h-screen bg-navy-50">
      <div className="flex">
        <aside className="w-64 bg-navy-900 text-white min-h-screen p-6">
          <div className="mb-8">
            <h1 className="text-2xl font-extrabold">Admin</h1>
            <p className="text-sm text-navy-300 mt-1">{user.email}</p>
            <div className="mt-2 flex flex-wrap gap-1">
              {displayRoles.map(role => (
                <span key={role} className="px-2 py-0.5 bg-primary-600 rounded text-xs font-semibold">
                  {role.replace('_', ' ')}
                </span>
              ))}
            </div>
          </div>
          <nav className="space-y-1">
            {navItems.map(item => (
              <Link key={item.href} href={item.href}
                className="flex items-center gap-3 px-3 py-2 rounded-lg hover:bg-navy-800 transition-colors">
                <item.icon className="size-5" />
                <span className="font-medium">{item.label}</span>
              </Link>
            ))}
          </nav>
          <Link href="/" className="mt-8 flex items-center gap-3 px-3 py-2 rounded-lg hover:bg-navy-800 text-navy-300">
            Back to site
          </Link>
        </aside>
        <main className="flex-1 p-8">{children}</main>
      </div>
    </div>
  );
}
