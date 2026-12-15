# Phase 5 Part 1 - Admin Workspace, Moderation, Audit Logs
$ErrorActionPreference = "Stop"

function Save-File {
  param([string]$rel, [string]$content)
  $path = Join-Path $PSScriptRoot $rel
  $dir = Split-Path $path -Parent
  if (!(Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "âœ“ Created $rel"
}

# Migration: audit_logs
Save-File "supabase/migrations/20261215000017_audit_logs.sql" @'
-- Phase 5: Audit logs for admin actions
CREATE TABLE audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  actor_email TEXT,
  action TEXT NOT NULL,
  resource_type TEXT NOT NULL,
  resource_id UUID,
  details JSONB,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_audit_logs_actor ON audit_logs(actor_id, created_at DESC);
CREATE INDEX idx_audit_logs_resource ON audit_logs(resource_type, resource_id, created_at DESC);
CREATE INDEX idx_audit_logs_action ON audit_logs(action, created_at DESC);

ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "audit_logs_insert_for_admin"
  ON audit_logs FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM user_roles
      WHERE user_id = auth.uid()
      AND role IN ('super_admin', 'finance_admin', 'business_moderator', 'event_moderator', 'support_admin', 'content_admin')
    )
  );

CREATE POLICY "audit_logs_select_for_admin"
  ON audit_logs FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM user_roles
      WHERE user_id = auth.uid()
      AND role IN ('super_admin', 'finance_admin', 'support_admin')
    )
  );
'@

# Migration: subscription_notifications
Save-File "supabase/migrations/20261215000018_subscription_notifications.sql" @'
-- Phase 5: Subscription renewal reminders
CREATE TABLE subscription_notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  subscription_id UUID REFERENCES subscriptions(id) ON DELETE CASCADE,
  notification_type TEXT NOT NULL,
  sent_at TIMESTAMPTZ DEFAULT NOW(),
  acknowledged_at TIMESTAMPTZ
);

CREATE INDEX idx_subscription_notifications_subscription
  ON subscription_notifications(subscription_id, notification_type);

ALTER TABLE subscription_notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "subscription_notifications_owner"
  ON subscription_notifications FOR ALL
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM subscriptions s
      JOIN businesses b ON b.id = s.business_id
      WHERE s.id = subscription_id AND b.owner_id = auth.uid()
    )
  );

CREATE POLICY "subscription_notifications_admin"
  ON subscription_notifications FOR ALL
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM user_roles
      WHERE user_id = auth.uid()
      AND role IN ('super_admin', 'finance_admin', 'support_admin')
    )
  );
'@

# Migration: system_health
Save-File "supabase/migrations/20261215000019_system_health.sql" @'
-- Phase 5: System health monitoring
CREATE TABLE system_health_checks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  check_type TEXT NOT NULL,
  status TEXT NOT NULL,
  details JSONB,
  checked_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_system_health_checks_type ON system_health_checks(check_type, checked_at DESC);

ALTER TABLE system_health_checks ENABLE ROW LEVEL SECURITY;

CREATE POLICY "system_health_checks_insert_for_admin"
  ON system_health_checks FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM user_roles
      WHERE user_id = auth.uid()
      AND role = 'super_admin'
    )
  );

CREATE POLICY "system_health_checks_select_for_admin"
  ON system_health_checks FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM user_roles
      WHERE user_id = auth.uid()
      AND role IN ('super_admin', 'finance_admin')
    )
  );
'@

# Admin utilities
Save-File "src/lib/admin/utils.ts" @'
import { createClient } from '@/lib/supabase/server';
import { redirect } from 'next/navigation';

export type AdminRole = 'super_admin' | 'finance_admin' | 'business_moderator' |
  'event_moderator' | 'support_admin' | 'content_admin';

export async function requireAdmin(requiredRoles?: AdminRole[]): Promise<string> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect('/login');

  const { data: userRoles } = await supabase
    .from('user_roles')
    .select('role')
    .eq('user_id', user.id);

  const roles = (userRoles?.map(r => r.role) || []) as AdminRole[];
  if (roles.length === 0) redirect('/');

  if (requiredRoles && !requiredRoles.some(r => roles.includes(r))) {
    redirect('/admin');
  }

  return user.id;
}

export async function getAdminRoles(): Promise<AdminRole[]> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return [];

  const { data: userRoles } = await supabase
    .from('user_roles')
    .select('role')
    .eq('user_id', user.id);

  return (userRoles?.map(r => r.role) || []) as AdminRole[];
}

export async function logAuditAction(
  action: string,
  resourceType: string,
  resourceId: string,
  details?: Record<string, any>
): Promise<void> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return;

  await supabase.from('audit_logs').insert({
    actor_id: user.id,
    actor_email: user.email,
    action,
    resource_type: resourceType,
    resource_id: resourceId,
    details: details || {}
  });
}
'@

# Admin server actions
Save-File "src/lib/admin/actions.ts" @'
'use server';

import { createClient } from '@/lib/supabase/server';
import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { requireAdmin, logAuditAction } from './utils';

export async function approveBusiness(businessId: string): Promise<{ success: boolean; error?: string }> {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = await createClient();
  const { error } = await supabase
    .from('businesses')
    .update({ moderation_status: 'approved', publication_status: 'published' })
    .eq('id', businessId);

  if (error) return { success: false, error: error.message };

  await logAuditAction('approve_business', 'business', businessId);
  revalidatePath('/admin/businesses');
  revalidatePath('/biz');
  return { success: true };
}

export async function rejectBusiness(businessId: string, reason: string): Promise<{ success: boolean; error?: string }> {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = await createClient();
  const { error } = await supabase
    .from('businesses')
    .update({ moderation_status: 'rejected' })
    .eq('id', businessId);

  if (error) return { success: false, error: error.message };

  await logAuditAction('reject_business', 'business', businessId, { reason });
  revalidatePath('/admin/businesses');
  return { success: true };
}

export async function suspendBusiness(businessId: string, reason: string): Promise<{ success: boolean; error?: string }> {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = await createClient();
  const { error } = await supabase
    .from('businesses')
    .update({ moderation_status: 'suspended', publication_status: 'unpublished' })
    .eq('id', businessId);

  if (error) return { success: false, error: error.message };

  await logAuditAction('suspend_business', 'business', businessId, { reason });
  revalidatePath('/admin/businesses');
  revalidatePath('/biz');
  return { success: true };
}

export async function approveEvent(eventId: string): Promise<{ success: boolean; error?: string }> {
  await requireAdmin(['super_admin', 'event_moderator']);
  const supabase = await createClient();
  const { error } = await supabase
    .from('events')
    .update({ status: 'approved', published: true })
    .eq('id', eventId);

  if (error) return { success: false, error: error.message };

  await logAuditAction('approve_event', 'event', eventId);
  revalidatePath('/admin/events');
  revalidatePath('/events');
  return { success: true };
}

export async function rejectEvent(eventId: string, reason: string): Promise<{ success: boolean; error?: string }> {
  await requireAdmin(['super_admin', 'event_moderator']);
  const supabase = await createClient();
  const { error } = await supabase
    .from('events')
    .update({ status: 'rejected', published: false })
    .eq('id', eventId);

  if (error) return { success: false, error: error.message };

  await logAuditAction('reject_event', 'event', eventId, { reason });
  revalidatePath('/admin/events');
  return { success: true };
}

export async function verifyBusiness(businessId: string): Promise<{ success: boolean; error?: string }> {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = await createClient();
  const { error } = await supabase
    .from('businesses')
    .update({ verification_status: 'verified' })
    .eq('id', businessId);

  if (error) return { success: false, error: error.message };

  await logAuditAction('verify_business', 'business', businessId);
  revalidatePath('/admin/businesses');
  revalidatePath('/biz');
  return { success: true };
}

export async function approveReview(reviewId: string): Promise<{ success: boolean; error?: string }> {
  await requireAdmin(['super_admin', 'content_admin']);
  const supabase = await createClient();
  const { error } = await supabase
    .from('reviews')
    .update({ moderation_status: 'approved' })
    .eq('id', reviewId);

  if (error) return { success: false, error: error.message };

  await logAuditAction('approve_review', 'review', reviewId);
  revalidatePath('/admin/reviews');
  return { success: true };
}

export async function rejectReview(reviewId: string, reason: string): Promise<{ success: boolean; error?: string }> {
  await requireAdmin(['super_admin', 'content_admin']);
  const supabase = await createClient();
  const { error } = await supabase
    .from('reviews')
    .update({ moderation_status: 'rejected' })
    .eq('id', reviewId);

  if (error) return { success: false, error: error.message };

  await logAuditAction('reject_review', 'review', reviewId, { reason });
  revalidatePath('/admin/reviews');
  return { success: true };
}
'@

# Admin workspace layout
Save-File "src/app/(admin)/admin/layout.tsx" @'
import { createClient } from '@/lib/supabase/server';
import { redirect } from 'next/navigation';
import Link from 'next/link';
import { Shield, Building2, Calendar, CreditCard, Users, Settings, Activity, FileText } from 'lucide-react';

export default async function AdminLayout({ children }: { children: React.ReactNode }) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect('/login');

  const { data: userRoles } = await supabase
    .from('user_roles')
    .select('role')
    .eq('user_id', user.id);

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
            <h1 className="text-2xl font-extrabold">Admin Workspace</h1>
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
              <Link
                key={item.href}
                href={item.href}
                className="flex items-center gap-3 px-3 py-2 rounded-lg hover:bg-navy-800 transition-colors"
              >
                <item.icon className="size-5" />
                <span className="font-medium">{item.label}</span>
              </Link>
            ))}
          </nav>
          <Link
            href="/"
            className="mt-8 flex items-center gap-3 px-3 py-2 rounded-lg hover:bg-navy-800 transition-colors text-navy-300"
          >
            â† Back to site
          </Link>
        </aside>
        <main className="flex-1 p-8">
          {children}
        </main>
      </div>
    </div>
  );
}
'@

# Admin overview page
Save-File "src/app/(admin)/admin/page.tsx" @'
import { createClient } from '@/lib/supabase/server';
import { Building2, Calendar, CreditCard, Users, Activity, AlertCircle } from 'lucide-react';

export default async function AdminOverview() {
  const supabase = await createClient();

  const [
    { count: businessCount },
    { count: pendingBusinessCount },
    { count: eventCount },
    { count: pendingEventCount },
    { count: subscriptionCount },
    { count: userCount },
    { count: reviewCount },
    { count: pendingReviewCount }
  ] = await Promise.all([
    supabase.from('businesses').select('*', { count: 'exact', head: true }),
    supabase.from('businesses').select('*', { count: 'exact', head: true }).eq('moderation_status', 'pending_review'),
    supabase.from('events').select('*', { count: 'exact', head: true }),
    supabase.from('events').select('*', { count: 'exact', head: true }).eq('status', 'pending_review'),
    supabase.from('subscriptions').select('*', { count: 'exact', head: true }).eq('status', 'active'),
    supabase.from('profiles').select('*', { count: 'exact', head: true }),
    supabase.from('reviews').select('*', { count: 'exact', head: true }),
    supabase.from('reviews').select('*', { count: 'exact', head: true }).eq('moderation_status', 'pending_review'),
  ]);

  const stats = [
    { label: 'Total Businesses', value: businessCount, icon: Building2, color: 'bg-blue-500' },
    { label: 'Pending Businesses', value: pendingBusinessCount, icon: AlertCircle, color: 'bg-amber-500' },
    { label: 'Total Events', value: eventCount, icon: Calendar, color: 'bg-purple-500' },
    { label: 'Pending Events', value: pendingEventCount, icon: AlertCircle, color: 'bg-amber-500' },
    { label: 'Active Subscriptions', value: subscriptionCount, icon: CreditCard, color: 'bg-green-500' },
    { label: 'Total Users', value: userCount, icon: Users, color: 'bg-indigo-500' },
    { label: 'Total Reviews', value: reviewCount, icon: Activity, color: 'bg-pink-500' },
    { label: 'Pending Reviews', value: pendingReviewCount, icon: AlertCircle, color: 'bg-amber-500' },
  ];

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Admin Overview</h1>
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        {stats.map(stat => (
          <div key={stat.label} className="bg-white rounded-xl p-6 shadow-sm border border-line">
            <div className="flex items-center justify-between mb-4">
              <div className={`${stat.color} p-3 rounded-lg`}>
                <stat.icon className="size-6 text-white" />
              </div>
            </div>
            <p className="text-sm text-navy-600 mb-1">{stat.label}</p>
            <p className="text-3xl font-extrabold text-navy-900">{stat.value}</p>
          </div>
        ))}
      </div>
    </div>
  );
}
'@

# Admin businesses page
Save-File "src/app/(admin)/admin/businesses/page.tsx" @'
import { createClient } from '@/lib/supabase/server';
import Link from 'next/link';
import { Building2, Check, X, AlertCircle } from 'lucide-react';
import { ApproveBusinessButton, RejectBusinessButton, SuspendBusinessButton } from './actions-client';

export default async function AdminBusinessesPage() {
  const supabase = await createClient();
  const { data: businesses } = await supabase
    .from('businesses')
    .select('*, profiles(full_name, email)')
    .order('created_at', { ascending: false })
    .limit(100);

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
              <th className="text-left p-4 font-semibold text-navy-700">Created</th>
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
                      {business.logo_url ? (
                        <img src={business.logo_url} alt="" className="size-10 rounded-lg object-cover" />
                      ) : (
                        <div className="size-10 rounded-lg bg-primary-100 grid place-items-center">
                          <Building2 className="size-5 text-primary-600" />
                        </div>
                      )}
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
                      }`}>
                        {business.moderation_status}
                      </span>
                      <span className={`px-2 py-1 rounded text-xs font-semibold ${
                        business.verification_status === 'verified' ? 'bg-blue-100 text-blue-700' :
                        'bg-gray-100 text-gray-700'
                      }`}>
                        {business.verification_status}
                      </span>
                    </div>
                  </td>
                  <td className="p-4 text-sm text-navy-600">
                    {new Date(business.created_at).toLocaleDateString()}
                  </td>
                  <td className="p-4">
                    <div className="flex gap-2 justify-end">
                      {business.moderation_status === 'pending_review' && (
                        <>
                          <ApproveBusinessButton businessId={business.id} />
                          <RejectBusinessButton businessId={business.id} />
                        </>
                      )}
                      {business.moderation_status === 'approved' && (
                        <SuspendBusinessButton businessId={business.id} />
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
'@

# Admin businesses client actions
Save-File "src/app/(admin)/admin/businesses/actions-client.tsx" @'
'use client';

import { approveBusiness, rejectBusiness, suspendBusiness } from '@/lib/admin/actions';
import { Check, X, AlertCircle } from 'lucide-react';
import { useState } from 'react';

export function ApproveBusinessButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button
      onClick={async () => {
        setLoading(true);
        await approveBusiness(businessId);
        setLoading(false);
      }}
      disabled={loading}
      className="px-3 py-1 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 disabled:opacity-50"
    >
      <Check className="size-4" />
    </button>
  );
}

export function RejectBusinessButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button
      onClick={async () => {
        const reason = prompt('Rejection reason:');
        if (!reason) return;
        setLoading(true);
        await rejectBusiness(businessId, reason);
        setLoading(false);
      }}
      disabled={loading}
      className="px-3 py-1 bg-red-600 text-white rounded-lg text-sm font-semibold hover:bg-red-700 disabled:opacity-50"
    >
      <X className="size-4" />
    </button>
  );
}

export function SuspendBusinessButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button
      onClick={async () => {
        const reason = prompt('Suspension reason:');
        if (!reason) return;
        setLoading(true);
        await suspendBusiness(businessId, reason);
        setLoading(false);
      }}
      disabled={loading}
      className="px-3 py-1 bg-amber-600 text-white rounded-lg text-sm font-semibold hover:bg-amber-700 disabled:opacity-50"
    >
      <AlertCircle className="size-4" />
    </button>
  );
}
'@

# Admin events page
Save-File "src/app/(admin)/admin/events/page.tsx" @'
import { createClient } from '@/lib/supabase/server';
import { Calendar, Check, X } from 'lucide-react';
import { ApproveEventButton, RejectEventButton } from './actions-client';

export default async function AdminEventsPage() {
  const supabase = await createClient();
  const { data: events } = await supabase
    .from('events')
    .select('*, businesses(name)')
    .order('created_at', { ascending: false })
    .limit(100);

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
                  <td className="p-4 text-sm text-navy-600">
                    {new Date(event.starts_at).toLocaleDateString()}
                  </td>
                  <td className="p-4">
                    <span className={`px-2 py-1 rounded text-xs font-semibold ${
                      event.status === 'approved' ? 'bg-green-100 text-green-700' :
                      event.status === 'rejected' ? 'bg-red-100 text-red-700' :
                      'bg-gray-100 text-gray-700'
                    }`}>
                      {event.status}
                    </span>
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
'@

# Admin events client actions
Save-File "src/app/(admin)/admin/events/actions-client.tsx" @'
'use client';

import { approveEvent, rejectEvent } from '@/lib/admin/actions';
import { Check, X } from 'lucide-react';
import { useState } from 'react';

export function ApproveEventButton({ eventId }: { eventId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button
      onClick={async () => {
        setLoading(true);
        await approveEvent(eventId);
        setLoading(false);
      }}
      disabled={loading}
      className="px-3 py-1 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 disabled:opacity-50"
    >
      <Check className="size-4" />
    </button>
  );
}

export function RejectEventButton({ eventId }: { eventId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button
      onClick={async () => {
        const reason = prompt('Rejection reason:');
        if (!reason) return;
        setLoading(true);
        await rejectEvent(eventId, reason);
        setLoading(false);
      }}
      disabled={loading}
      className="px-3 py-1 bg-red-600 text-white rounded-lg text-sm font-semibold hover:bg-red-700 disabled:opacity-50"
    >
      <X className="size-4" />
    </button>
  );
}
'@

Write-Host "`nâœ… Phase 5 Part 1 installer created successfully!"
Write-Host "`nRun: powershell -NoProfile -ExecutionPolicy Bypass -File .\phase5-part1-setup.ps1"
