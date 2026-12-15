$ErrorActionPreference = "Stop"

function Save-File {
  param([string]$rel, [string]$content)
  $path = Join-Path $PSScriptRoot $rel
  $dir = Split-Path $path -Parent
  if (!(Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "created $rel"
}

Save-File "supabase/migrations/20261215000017_admin.sql" @"
-- Phase 5: Audit logs + admin notifications
CREATE TABLE audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  actor_email TEXT,
  action TEXT NOT NULL,
  resource_type TEXT NOT NULL,
  resource_id UUID,
  details JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_audit_actor ON audit_logs(actor_id, created_at DESC);
CREATE INDEX idx_audit_resource ON audit_logs(resource_type, resource_id, created_at DESC);
CREATE INDEX idx_audit_action ON audit_logs(action, created_at DESC);

ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "audit_insert_admin" ON audit_logs FOR INSERT TO authenticated
  WITH CHECK (EXISTS (SELECT 1 FROM user_roles WHERE user_id = auth.uid() AND role IN ('super_admin','finance_admin','business_moderator','event_moderator','support_admin','content_admin')));

CREATE POLICY "audit_select_admin" ON audit_logs FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM user_roles WHERE user_id = auth.uid() AND role IN ('super_admin','finance_admin','support_admin')));

CREATE TABLE admin_notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  type TEXT NOT NULL,
  title TEXT NOT NULL,
  body TEXT,
  resource_type TEXT,
  resource_id UUID,
  is_read BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_notif_recipient ON admin_notifications(recipient_id, is_read, created_at DESC);

ALTER TABLE admin_notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "notif_own" ON admin_notifications FOR ALL TO authenticated
  USING (recipient_id = auth.uid()) WITH CHECK (recipient_id = auth.uid());
"@

Save-File "src/lib/admin/actions.ts" @"
'use server';

import { createClient } from '@/lib/supabase/server';
import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';

export type AdminRole = 'super_admin' | 'finance_admin' | 'business_moderator' | 'event_moderator' | 'support_admin' | 'content_admin';

export async function requireAdmin(requiredRoles?: AdminRole[]): Promise<string> {
  const supabase = createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect('/login');
  const { data: userRoles } = await supabase.from('user_roles').select('role').eq('user_id', user.id);
  const roles = (userRoles?.map(r => r.role) || []) as AdminRole[];
  if (roles.length === 0) redirect('/');
  if (requiredRoles && !requiredRoles.some(r => roles.includes(r))) redirect('/admin');
  return user.id;
}

export async function logAudit(action: string, resourceType: string, resourceId: string, details?: Record<string, any>) {
  const supabase = createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return;
  await supabase.from('audit_logs').insert({
    actor_id: user.id, actor_email: user.email, action, resource_type: resourceType,
    resource_id: resourceId, details: details || {}
  });
}

export async function approveBusiness(businessId: string) {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = createClient();
  const { error } = await supabase.from('businesses').update({ moderation_status: 'approved', publication_status: 'published' }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('approve_business', 'business', businessId);
  revalidatePath('/admin/businesses');
  revalidatePath('/biz');
  return { success: true };
}

export async function rejectBusiness(businessId: string, reason: string) {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = createClient();
  const { error } = await supabase.from('businesses').update({ moderation_status: 'rejected' }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('reject_business', 'business', businessId, { reason });
  revalidatePath('/admin/businesses');
  return { success: true };
}

export async function suspendBusiness(businessId: string, reason: string) {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = createClient();
  const { error } = await supabase.from('businesses').update({ moderation_status: 'suspended', publication_status: 'unpublished' }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('suspend_business', 'business', businessId, { reason });
  revalidatePath('/admin/businesses');
  revalidatePath('/biz');
  return { success: true };
}

export async function approveEvent(eventId: string) {
  await requireAdmin(['super_admin', 'event_moderator']);
  const supabase = createClient();
  const { error } = await supabase.from('events').update({ status: 'approved', published: true }).eq('id', eventId);
  if (error) return { success: false, error: error.message };
  await logAudit('approve_event', 'event', eventId);
  revalidatePath('/admin/events');
  revalidatePath('/events');
  return { success: true };
}

export async function rejectEvent(eventId: string, reason: string) {
  await requireAdmin(['super_admin', 'event_moderator']);
  const supabase = createClient();
  const { error } = await supabase.from('events').update({ status: 'rejected', published: false }).eq('id', eventId);
  if (error) return { success: false, error: error.message };
  await logAudit('reject_event', 'event', eventId, { reason });
  revalidatePath('/admin/events');
  return { success: true };
}

export async function verifyBusiness(businessId: string) {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = createClient();
  const { error } = await supabase.from('businesses').update({ verification_status: 'verified' }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('verify_business', 'business', businessId);
  revalidatePath('/admin/businesses');
  revalidatePath('/biz');
  return { success: true };
}
"@

Save-File "src/app/(admin)/admin/layout.tsx" @"
import { createClient } from '@/lib/supabase/server';
import { redirect } from 'next/navigation';
import Link from 'next/link';
import { Shield, Building2, Calendar, CreditCard, Users, Settings, Activity, FileText } from 'lucide-react';

export default async function AdminLayout({ children }: { children: React.ReactNode }) {
  const supabase = createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect('/login');
  const { data: userRoles } = await supabase.from('user_roles').select('role').eq('user_id', user.id);
  const roles = userRoles?.map(r => r.role) || [];
  if (roles.length === 0) redirect('/');

  const navItems = [
    { href: '/admin', label: 'Overview', icon: Shield },
    { href: '/admin/businesses', label: 'Businesses', icon: Building2 },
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
              {roles.map(role => (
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
"@

Save-File "src/app/(admin)/admin/page.tsx" @"
import { createClient } from '@/lib/supabase/server';
import { Building2, Calendar, CreditCard, Users, Activity, AlertCircle } from 'lucide-react';

export default async function AdminOverview() {
  const supabase = createClient();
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
            <p className="text-3xl font-extrabold text-navy-900">{stat.count}</p>
          </div>
        ))}
      </div>
    </div>
  );
}
"@

Save-File "src/app/(admin)/admin/businesses/page.tsx" @"
import { createClient } from '@/lib/supabase/server';
import Link from 'next/link';
import { Building2 } from 'lucide-react';
import { ApproveButton, RejectButton, SuspendButton } from './actions-client';

export default async function AdminBusinessesPage() {
  const supabase = createClient();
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
                      <span className={`px-2 py-1 rounded text-xs font-semibold ${
                        business.moderation_status === 'approved' ? 'bg-green-100 text-green-700' :
                        business.moderation_status === 'rejected' ? 'bg-red-100 text-red-700' :
                        business.moderation_status === 'suspended' ? 'bg-amber-100 text-amber-700' :
                        'bg-gray-100 text-gray-700'
                      }`}>{business.moderation_status}</span>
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
"@

Save-File "src/app/(admin)/admin/businesses/actions-client.tsx" @"
'use client';
import { approveBusiness, rejectBusiness, suspendBusiness } from '@/lib/admin/actions';
import { Check, X, AlertCircle } from 'lucide-react';
import { useState } from 'react';

export function ApproveButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button onClick={async () => { setLoading(true); await approveBusiness(businessId); setLoading(false); }}
      disabled={loading}
      className="px-3 py-1 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 disabled:opacity-50">
      <Check className="size-4 inline" />
    </button>
  );
}

export function RejectButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button onClick={async () => {
      const reason = prompt('Rejection reason:');
      if (!reason) return;
      setLoading(true); await rejectBusiness(businessId, reason); setLoading(false);
    }} disabled={loading}
      className="px-3 py-1 bg-red-600 text-white rounded-lg text-sm font-semibold hover:bg-red-700 disabled:opacity-50">
      <X className="size-4 inline" />
    </button>
  );
}

export function SuspendButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button onClick={async () => {
      const reason = prompt('Suspension reason:');
      if (!reason) return;
      setLoading(true); await suspendBusiness(businessId, reason); setLoading(false);
    }} disabled={loading}
      className="px-3 py-1 bg-amber-600 text-white rounded-lg text-sm font-semibold hover:bg-amber-700 disabled:opacity-50">
      <AlertCircle className="size-4 inline" />
    </button>
  );
}
"@

Save-File "src/app/(admin)/admin/events/page.tsx" @"
import { createClient } from '@/lib/supabase/server';
import { ApproveEventButton, RejectEventButton } from './actions-client';

export default async function AdminEventsPage() {
  const supabase = createClient();
  const { data: events } = await supabase
    .from('events').select('*, businesses(name)')
    .order('created_at', { ascending: false }).limit(100);

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Event Management</h1>
      <div className="bg-white rounded-xl shadow-sm border border-line overflow-hidden">
        <table className="w-full">
          <thead className="bg-navy-50 border-b border-line">
            <tr>
              <th className="text-left p-4 font-semibold text-navy-700">Event</th>
              <th className="text-left p-4 font-semibold text-navy-700">Business</th>
              <th className="text-left p-4 font-semibold text-navy-700">Date</th>
              <th className="text-left p-4 font-semibold text-navy-700">Status</th>
              <th className="text-right p-4 font-semibold text-navy-700">Actions</th>
            </tr>
          </thead>
          <tbody>
            {events?.map(event => {
              const business = event.businesses as any;
              return (
                <tr key={event.id} className="border-b border-line hover:bg-navy-50">
                  <td className="p-4">
                    <p className="font-semibold text-navy-900">{event.title}</p>
                    <p className="text-xs text-navy-600">{event.location}</p>
                  </td>
                  <td className="p-4 text-sm text-navy-900">{business?.name}</td>
                  <td className="p-4 text-sm text-navy-600">{new Date(event.starts_at).toLocaleDateString()}</td>
                  <td className="p-4">
                    <span className={`px-2 py-1 rounded text-xs font-semibold ${
                      event.status === 'approved' ? 'bg-green-100 text-green-700' :
                      event.status === 'rejected' ? 'bg-red-100 text-red-700' :
                      'bg-gray-100 text-gray-700'
                    }`}>{event.status}</span>
                  </td>
                  <td className="p-4">
                    <div className="flex gap-2 justify-end">
                      {event.status === 'pending_review' && (
                        <>
                          <ApproveEventButton eventId={event.id} />
                          <RejectEventButton eventId={event.id} />
                        </>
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
"@

Save-File "src/app/(admin)/admin/events/actions-client.tsx" @"
'use client';
import { approveEvent, rejectEvent } from '@/lib/admin/actions';
import { Check, X } from 'lucide-react';
import { useState } from 'react';

export function ApproveEventButton({ eventId }: { eventId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button onClick={async () => { setLoading(true); await approveEvent(eventId); setLoading(false); }}
      disabled={loading}
      className="px-3 py-1 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 disabled:opacity-50">
      <Check className="size-4 inline" />
    </button>
  );
}

export function RejectEventButton({ eventId }: { eventId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button onClick={async () => {
      const reason = prompt('Rejection reason:');
      if (!reason) return;
      setLoading(true); await rejectEvent(eventId, reason); setLoading(false);
    }} disabled={loading}
      className="px-3 py-1 bg-red-600 text-white rounded-lg text-sm font-semibold hover:bg-red-700 disabled:opacity-50">
      <X className="size-4 inline" />
    </button>
  );
}
"@

Save-File "src/app/(admin)/admin/subscriptions/page.tsx" @"
import { createClient } from '@/lib/supabase/server';

export default async function AdminSubscriptionsPage() {
  const supabase = createClient();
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
                    <span className={`px-2 py-1 rounded text-xs font-semibold ${
                      sub.status === 'active' ? 'bg-green-100 text-green-700' :
                      sub.status === 'cancelled' ? 'bg-red-100 text-red-700' :
                      'bg-gray-100 text-gray-700'
                    }`}>{sub.status}</span>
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
"@

Save-File "src/app/(admin)/admin/payments/page.tsx" @"
import { createClient } from '@/lib/supabase/server';
import { Check, X, Clock } from 'lucide-react';

export default async function AdminPaymentsPage() {
  const supabase = createClient();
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
          <p className="text-3xl font-extrabold text-navy-900">₦{totalRevenue.toLocaleString()}</p>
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
                    <p className="font-semibold text-navy-900">₦{Number(txn.amount).toLocaleString()}</p>
                    <p className="text-xs text-navy-600">{txn.type}</p>
                  </td>
                  <td className="p-4">
                    <span className={`px-2 py-1 rounded text-xs font-semibold inline-flex items-center gap-1 ${
                      txn.status === 'successful' ? 'bg-green-100 text-green-700' :
                      txn.status === 'failed' ? 'bg-red-100 text-red-700' :
                      'bg-amber-100 text-amber-700'
                    }`}>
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
"@

Save-File "src/app/(admin)/admin/users/page.tsx" @"
import { createClient } from '@/lib/supabase/server';
import { Users } from 'lucide-react';

export default async function AdminUsersPage() {
  const supabase = createClient();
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
"@

Save-File "src/app/(admin)/admin/analytics/page.tsx" @"
import { createClient } from '@/lib/supabase/server';
import { Activity, TrendingUp, Users, Building2 } from 'lucide-react';

export default async function AdminAnalyticsPage() {
  const supabase = createClient();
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
"@

Save-File "src/app/(admin)/admin/audit-logs/page.tsx" @"
import { createClient } from '@/lib/supabase/server';
import { FileText, User } from 'lucide-react';

export default async function AdminAuditLogsPage() {
  const supabase = createClient();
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
"@

Save-File "src/app/(admin)/admin/settings/page.tsx" @"
import { createClient } from '@/lib/supabase/server';
import { Settings, Globe, CreditCard } from 'lucide-react';

export default async function AdminSettingsPage() {
  const supabase = createClient();
  const { data: countries } = await supabase
    .from('countries').select('*, country_payment_gateways(*)').order('code');

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Platform Settings</h1>
      <div className="bg-white rounded-xl p-6 shadow-sm border border-line">
        <div className="flex items-center gap-3 mb-4">
          <Globe className="size-6 text-primary-600" />
          <h2 className="text-xl font-bold text-navy-900">Country & Payment Gateways</h2>
        </div>
        <div className="space-y-4">
          {countries?.map(country => {
            const gateways = (country.country_payment_gateways as any[]) || [];
            return (
              <div key={country.id} className="border border-line rounded-lg p-4">
                <div className="flex items-center justify-between mb-3">
                  <div>
                    <h3 className="font-semibold text-navy-900">{country.name}</h3>
                    <p className="text-sm text-navy-600">{country.code} - {country.currency_code}</p>
                  </div>
                  <span className={`px-3 py-1 rounded-full text-xs font-semibold ${
                    country.is_active ? 'bg-green-100 text-green-700' : 'bg-gray-100 text-gray-700'
                  }`}>{country.is_active ? 'Active' : 'Inactive'}</span>
                </div>
                <div className="flex flex-wrap gap-2">
                  {gateways.map(gw => (
                    <div key={gw.id} className="flex items-center gap-2 px-3 py-2 bg-navy-50 rounded-lg">
                      <CreditCard className="size-4 text-primary-600" />
                      <span className="text-sm font-medium text-navy-900">{gw.gateway}</span>
                      <span className={`text-xs px-2 py-0.5 rounded ${
                        gw.is_enabled ? 'bg-green-100 text-green-700' : 'bg-gray-100 text-gray-700'
                      }`}>{gw.is_enabled ? 'Enabled' : 'Disabled'}</span>
                    </div>
                  ))}
                </div>
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
}
"@

Write-Host "Phase 5 installer created successfully!" -ForegroundColor Green
Write-Host ""
Write-Host "Run: powershell -NoProfile -ExecutionPolicy Bypass -File .\phase5-setup.ps1"
Write-Host "Then: npx supabase db push --remote"
Write-Host "Then: npm run build"