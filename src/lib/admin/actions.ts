'use server';
import { getCurrentUser, isAllowlistedAdmin, ensureSuperAdmin } from '@/lib/auth/guards';

import { createClient } from '@/lib/supabase/server';
import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';

export type AdminRole = 'super_admin' | 'finance_admin' | 'business_moderator' | 'event_moderator' | 'support_admin' | 'content_admin';

export async function requireAdmin(requiredRoles?: AdminRole[]): Promise<string> {
  const user = await getCurrentUser();
  if (!user) redirect('/login');
  if (isAllowlistedAdmin(user)) await ensureSuperAdmin(user);
  const supabase = await createClient();
  const { data: userRoles } = await supabase.from('user_roles').select('role').eq('user_id', user.id);
  let roles = (userRoles?.map(r => r.role) || []) as AdminRole[];
  if (roles.length === 0 && isAllowlistedAdmin(user)) roles = ['super_admin'];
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
  const db = supabase as any;
  const { data: submission } = await db.from('businesses').select('submission_status').eq('id', businessId).maybeSingle();
  if (!submission || submission.submission_status !== 'submitted') return { success: false, error: 'This business has not completed paid submission.' };
  const { data: paidListing } = await db.from('transactions')
    .select('id').eq('business_id', businessId)
    .eq('transaction_type', 'listing_fee').eq('payment_status', 'successful')
    .limit(1).maybeSingle();
  if (!paidListing) return { success: false, error: 'The listing fee has not been verified. This business cannot be published yet.' };

  const { error: locationError } = await db.from('business_locations')
    .update({ moderation_status: 'approved', publication_status: 'published' })
    .eq('business_id', businessId);
  if (locationError) return { success: false, error: locationError.message };

  const { error } = await db.from('businesses').update({
    moderation_status: 'approved', publication_status: 'published',
    submission_status: 'completed', rejection_reason: null,
  }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('approve_business', 'business', businessId);
  revalidatePath('/admin/businesses');
  revalidatePath('/dashboard/businesses');
  revalidatePath('/');
  revalidatePath('/biz');
  return { success: true };
}

export async function rejectBusiness(businessId: string, reason: string) {
  await requireAdmin(['super_admin', 'business_moderator']);
  const cleanReason = reason.trim();
  if (cleanReason.length < 5) return { success: false, error: 'Provide a rejection reason of at least 5 characters.' };
  const supabase = await createClient();
  const db = supabase as any;
  const { data: submission } = await db.from('businesses').select('submission_status').eq('id', businessId).maybeSingle();
  if (!submission || submission.submission_status !== 'submitted') return { success: false, error: 'This business has not completed paid submission.' };
  const { data: paidListing } = await db.from('transactions').select('id')
    .eq('business_id', businessId).eq('transaction_type', 'listing_fee')
    .eq('payment_status', 'successful').limit(1).maybeSingle();
  if (!paidListing) return { success: false, error: 'The listing fee has not been verified.' };
  const { error: locationError } = await db.from('business_locations')
    .update({ moderation_status: 'rejected', publication_status: 'unpublished' })
    .eq('business_id', businessId);
  if (locationError) return { success: false, error: locationError.message };
  const { error } = await db.from('businesses').update({
    moderation_status: 'rejected', publication_status: 'unpublished', rejection_reason: cleanReason,
  }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('reject_business', 'business', businessId, { reason: cleanReason });
  revalidatePath('/admin/businesses');
  revalidatePath('/dashboard/businesses');
  revalidatePath('/');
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

export async function saveListingFeePrice(formData: FormData) {
  const adminId = await requireAdmin(['super_admin', 'finance_admin']);
  const countryCode = String(formData.get('country_code') || '').trim().toUpperCase();
  const currencyCode = String(formData.get('currency_code') || '').trim().toUpperCase();
  const amount = Number(formData.get('amount'));
  const isActive = formData.get('is_active') === 'on';
  if (!/^[A-Z]{2}$/.test(countryCode) || !/^[A-Z]{3}$/.test(currencyCode) || !Number.isFinite(amount) || amount <= 0) {
    return { success: false, error: 'Enter a valid country, supported currency and amount greater than zero.' };
  }

  const supabase = await createClient();
  const db = supabase as any;
  const { data: allowed } = await db.from('flutterwave_country_currencies')
    .select('currency_code').eq('country_code', countryCode).eq('currency_code', currencyCode).maybeSingle();
  if (!allowed) return { success: false, error: 'That currency is not enabled for Flutterwave collections in this country.' };

  const { data: savedFee, error } = await db.from('listing_fee_prices').upsert({
    country_code: countryCode, currency_code: currencyCode, amount,
    is_active: isActive, updated_by: adminId,
  }, { onConflict: 'country_code' }).select('id').single();
  if (error || !savedFee) return { success: false, error: error?.message ?? 'Could not save fee.' };
  await logAudit('update_listing_fee_price', 'listing_fee_price', savedFee.id, { countryCode, currencyCode, amount, isActive });
  revalidatePath('/admin/pricing');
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
