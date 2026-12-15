'use server';

import { createClient } from '@/lib/supabase/server';
import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';

export type AdminRole = 'super_admin' | 'finance_admin' | 'business_moderator' | 'event_moderator' | 'support_admin' | 'content_admin';

export async function requireAdmin(requiredRoles?: AdminRole[]): Promise<string> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect('/login');
  const { data: userRoles } = await supabase.from('user_roles').select('role').eq('user_id', user.id);
  const roles = (userRoles?.map(r => r.role) || []) as AdminRole[];
  if (roles.length === 0) redirect('/');
  if (requiredRoles && !requiredRoles.some(r => roles.includes(r))) redirect('/admin');
  return user.id;
}

export async function logAudit(action: string, resourceType: string, resourceId: string, details?: Record<string, any>) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return;
  await supabase.from('audit_logs').insert({
    actor_id: user.id, actor_email: user.email, action, resource_type: resourceType,
    resource_id: resourceId, details: details || {}
  });
}

export async function approveBusiness(businessId: string) {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = await createClient();
  const { error } = await supabase.from('businesses').update({ moderation_status: 'approved', publication_status: 'published' }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('approve_business', 'business', businessId);
  revalidatePath('/admin/businesses');
  revalidatePath('/biz');
  return { success: true };
}

export async function rejectBusiness(businessId: string, reason: string) {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = await createClient();
  const { error } = await supabase.from('businesses').update({ moderation_status: 'rejected' }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('reject_business', 'business', businessId, { reason });
  revalidatePath('/admin/businesses');
  return { success: true };
}

export async function suspendBusiness(businessId: string, reason: string) {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = await createClient();
  const { error } = await supabase.from('businesses').update({ moderation_status: 'suspended', publication_status: 'unpublished' }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('suspend_business', 'business', businessId, { reason });
  revalidatePath('/admin/businesses');
  revalidatePath('/biz');
  return { success: true };
}

export async function approveEvent(eventId: string) {
  await requireAdmin(['super_admin', 'event_moderator']);
  const supabase = await createClient();
  const { error } = await supabase.from('events').update({ status: 'approved', published: true }).eq('id', eventId);
  if (error) return { success: false, error: error.message };
  await logAudit('approve_event', 'event', eventId);
  revalidatePath('/admin/events');
  revalidatePath('/events');
  return { success: true };
}

export async function rejectEvent(eventId: string, reason: string) {
  await requireAdmin(['super_admin', 'event_moderator']);
  const supabase = await createClient();
  const { error } = await supabase.from('events').update({ status: 'rejected', published: false }).eq('id', eventId);
  if (error) return { success: false, error: error.message };
  await logAudit('reject_event', 'event', eventId, { reason });
  revalidatePath('/admin/events');
  return { success: true };
}

export async function verifyBusiness(businessId: string) {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = await createClient();
  const { error } = await supabase.from('businesses').update({ verification_status: 'verified' }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('verify_business', 'business', businessId);
  revalidatePath('/admin/businesses');
  revalidatePath('/biz');
  return { success: true };
}
