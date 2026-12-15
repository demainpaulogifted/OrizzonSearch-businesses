$ErrorActionPreference = 'Stop'
$repo = 'C:\Users\jo\Documents\OrizzonSearch-businesses'
if (-not (Test-Path -LiteralPath $repo)) { throw "Repository not found: $repo" }
Set-Location -LiteralPath $repo

function Read-RepoFile([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { throw "Required file missing: $Path" }
  return ([IO.File]::ReadAllText((Resolve-Path -LiteralPath $Path))).Replace("`r`n", "`n").Replace("`r", "`n")
}
function Write-RepoFile([string]$Path, [string]$Content) {
  $full = Join-Path $repo $Path
  $dir = Split-Path -Parent $full
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  if (Test-Path -LiteralPath $full) {
    $backup = "$full.before-paid-submissions"
    if (-not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $full -Destination $backup }
  }
  [IO.File]::WriteAllText($full, $Content, ([System.Text.UTF8Encoding]::new($false)))
}
function Replace-Once([string]$Text, [string]$Old, [string]$New, [string]$Label) {
  if (-not $Text.Contains($Old)) { throw "Could not find expected code section: $Label. No changes were written after this point." }
  return $Text.Replace($Old, $New)
}

# 1) Add the listing-fee and Flutterwave country/currency support migration.
$migrationPath = '.\supabase\migrations\20261215000018_paid_business_submissions.sql'
if (-not (Test-Path -LiteralPath $migrationPath)) {
@'
-- Paid business listing submissions, country-specific prices and supported Flutterwave collection currencies.

insert into public.currencies (code, name, symbol, decimals) values
  ('XAF','Central African CFA Franc','FCFA',0),
  ('XOF','West African CFA Franc','CFA',0),
  ('ZAR','South African Rand','R',2),
  ('MWK','Malawian Kwacha','MK',2),
  ('KES','Kenyan Shilling','KSh',2),
  ('UGX','Ugandan Shilling','USh',0),
  ('RWF','Rwandan Franc','FRw',0),
  ('TZS','Tanzanian Shilling','TSh',2),
  ('EGP','Egyptian Pound','E£',2)
on conflict (code) do update set name = excluded.name, symbol = excluded.symbol, decimals = excluded.decimals;

insert into public.countries (code, name, currency_code, phone_code) values
  ('CM','Cameroon','XAF','+237'),
  ('CI','Côte d’Ivoire','XOF','+225'),
  ('SN','Senegal','XOF','+221'),
  ('ZA','South Africa','ZAR','+27'),
  ('MW','Malawi','MWK','+265'),
  ('KE','Kenya','KES','+254'),
  ('UG','Uganda','UGX','+256'),
  ('RW','Rwanda','RWF','+250'),
  ('TZ','Tanzania','TZS','+255'),
  ('EG','Egypt','EGP','+20')
on conflict (code) do update set
  name = excluded.name,
  currency_code = excluded.currency_code,
  phone_code = excluded.phone_code,
  is_active = true;

-- This is a deliberately narrow allow-list: only currencies documented for the respective
-- Flutterwave collection regions are offered in the listing-fee currency selector.
create table if not exists public.flutterwave_country_currencies (
  country_code text not null references public.countries(code) on delete cascade,
  currency_code text not null references public.currencies(code),
  created_at timestamptz not null default now(),
  primary key (country_code, currency_code)
);

insert into public.flutterwave_country_currencies (country_code, currency_code) values
  ('NG','NGN'), ('US','USD'), ('GB','GBP'), ('GH','GHS'),
  ('CM','XAF'), ('CI','XOF'), ('SN','XOF'), ('ZA','ZAR'),
  ('MW','MWK'), ('KE','KES'), ('UG','UGX'), ('RW','RWF'),
  ('TZ','TZS'), ('EG','EGP')
on conflict do nothing;

create table if not exists public.listing_fee_prices (
  id uuid primary key default gen_random_uuid(),
  country_code text not null unique references public.countries(code) on delete cascade,
  currency_code text not null references public.currencies(code),
  amount numeric(12,2) not null check (amount > 0),
  is_active boolean not null default true,
  updated_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint listing_fee_country_currency_supported
    foreign key (country_code, currency_code)
    references public.flutterwave_country_currencies(country_code, currency_code)
);

create index if not exists listing_fee_prices_active_idx
  on public.listing_fee_prices(is_active, country_code);

alter table public.businesses
  add column if not exists rejection_reason text,
  add column if not exists submitted_at timestamptz;

alter table public.flutterwave_country_currencies enable row level security;
alter table public.listing_fee_prices enable row level security;

create policy "flutterwave_country_currencies_public_read"
  on public.flutterwave_country_currencies for select to anon, authenticated using (true);

create policy "listing_fee_prices_public_read"
  on public.listing_fee_prices for select to anon, authenticated using (is_active or public.is_admin());

create policy "listing_fee_prices_admin_manage"
  on public.listing_fee_prices for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

create trigger listing_fee_prices_updated_at
  before update on public.listing_fee_prices
  for each row execute function public.set_updated_at();
'@ | Set-Content -LiteralPath $migrationPath -Encoding utf8
}

# 2) Wire the existing three-step wizard submission to country pricing and Flutterwave checkout.
$businessPath = '.\src\lib\business\actions.ts'
$business = Read-RepoFile $businessPath
$newBusinessImports = @'
import { initialActionState, type ActionState } from "@/lib/validation";
import { randomUUID } from "node:crypto";
import { getFlutterwaveConfig, initializeFlutterwavePayment } from "@/lib/payments/flutterwave";
'@
$business = Replace-Once $business 'import { initialActionState, type ActionState } from "@/lib/validation";' $newBusinessImports 'business action imports'
$business = Replace-Once $business '  countryCode: z.string().length(2).optional().or(z.literal("")),' '  countryCode: z.string().length(2, "Choose the business country."),' 'business country validation'
$oldBlock = @'
  const supabase = await createClient();
  const slugCheck = await checkSlugAvailability(step1.data.slug);
'@
$newBlock = @'
  const supabase = await createClient();
  const db = supabase as any;
  if (!user.email) return { ok: false, message: null, error: "Your account needs an email address before payment." };

  const countryCode = step2.data.countryCode;
  const { data: fee, error: feeError } = await db
    .from("listing_fee_prices")
    .select("id, country_code, currency_code, amount")
    .eq("country_code", countryCode)
    .eq("is_active", true)
    .maybeSingle();
  if (feeError || !fee || Number(fee.amount) <= 0) {
    return { ok: false, message: null, error: "A listing fee has not been configured for this country yet. Please contact support." };
  }

  const { data: supportedCurrency } = await db
    .from("flutterwave_country_currencies")
    .select("currency_code")
    .eq("country_code", countryCode)
    .eq("currency_code", fee.currency_code)
    .maybeSingle();
  if (!supportedCurrency) {
    return { ok: false, message: null, error: "The configured listing currency is not enabled for Flutterwave collections in this country." };
  }

  const { data: gateway } = await db
    .from("payment_gateways")
    .select("id")
    .eq("provider", "flutterwave")
    .eq("country_code", countryCode)
    .eq("is_enabled", true)
    .maybeSingle();
  if (!gateway) {
    return { ok: false, message: null, error: "Flutterwave is not enabled for this country yet." };
  }

  const flutterwaveConfig = await getFlutterwaveConfig(countryCode);
  if (!flutterwaveConfig) {
    return { ok: false, message: null, error: "Flutterwave credentials are not fully configured for this country." };
  }

  const txRef = `ORZ-LIST-${randomUUID()}`;
  let paymentUrl: string;
  try {
    const checkout = await initializeFlutterwavePayment(
      flutterwaveConfig,
      Number(fee.amount),
      fee.currency_code,
      user.email,
      txRef
    );
    paymentUrl = checkout.link;
    if (!paymentUrl || !/^https:\/\//i.test(paymentUrl)) throw new Error("Invalid checkout link");
  } catch {
    return { ok: false, message: null, error: "Could not initialize Flutterwave checkout. Please try again." };
  }

  const slugCheck = await checkSlugAvailability(step1.data.slug);
'@
$business = Replace-Once $business 'Promise<ActionState & { businessId?: string; locationId?: string; slug?: string }>' 'Promise<ActionState & { businessId?: string; locationId?: string; slug?: string; paymentUrl?: string }>' 'submitBusiness payment URL return type'
$business = Replace-Once $business $oldBlock $newBlock 'listing fee and checkout initialization'
$business = Replace-Once $business 'submission_status: "submitted",' 'submission_status: "payment_pending",' 'business pending-payment state'
$insertBefore = @'
  // Clean up draft.
'@
$transactionInsert = @'
  // Persist the immutable price/currency snapshot before returning the checkout URL.
  const { error: transactionError } = await db.from("transactions").insert({
    user_id: user.id,
    business_id: biz.id,
    business_location_id: loc.id,
    transaction_type: "listing_fee",
    gateway_id: gateway.id,
    gateway_transaction_id: txRef,
    amount: Number(fee.amount),
    currency: fee.currency_code,
    payment_status: "pending",
    metadata: {
      country_code: countryCode,
      listing_fee_price_id: fee.id,
      price_snapshot_amount: Number(fee.amount),
      currency_snapshot: fee.currency_code,
    },
  });
  if (transactionError) {
    await db.from("businesses").delete().eq("id", biz.id);
    return { ok: false, message: null, error: "Could not create the payment record. Your saved draft is still available; please try again." };
  }

'@
$business = Replace-Once $business $insertBefore ($transactionInsert + $insertBefore) 'transaction snapshot insert'
$business = Replace-Once $business '    message: "Business submitted for review. You''ll be notified when it''s approved.",' '    message: "Your business details are saved. Complete the listing payment to submit it for review.",' 'payment-required success message'
$returnOld = @'
    slug: step1.data.slug,
  };
}
'@
$returnNew = @'
    slug: step1.data.slug,
    paymentUrl,
  };
}
'@
$business = Replace-Once $business $returnOld $returnNew 'return checkout URL'
Write-RepoFile $businessPath $business

# 3) Finish paid submissions from the Flutterwave webhook after API verification.
$webhookPath = '.\src\app\api\webhooks\flutterwave\route.ts'
$webhook = Read-RepoFile $webhookPath
$webhook = Replace-Once $webhook "select('id, gateway_id, gateway_transaction_id, amount, currency, payment_status')" "select('id, gateway_id, gateway_transaction_id, amount, currency, payment_status, transaction_type, business_id')" 'webhook transaction fields'
$webhookOldIdempotent = @'
  if (transaction.payment_status === 'successful') {
    return NextResponse.json({ received: true });
  }
'@
$webhookNewIdempotent = @'
  if (transaction.payment_status === 'successful') {
    if (transaction.transaction_type === 'listing_fee' && transaction.business_id) {
      await supabase.from('businesses')
        .update({ submission_status: 'submitted', submitted_at: new Date().toISOString() })
        .eq('id', transaction.business_id)
        .eq('submission_status', 'payment_pending');
    }
    return NextResponse.json({ received: true });
  }
'@
$webhook = Replace-Once $webhook $webhookOldIdempotent $webhookNewIdempotent 'webhook idempotent listing fulfillment'
$webhookOldEnd = @'
  if (updateError) {
    return NextResponse.json({ error: 'Could not update transaction' }, { status: 500 });
  }

  return NextResponse.json({ received: true });
'@
$webhookNewEnd = @'
  if (updateError) {
    return NextResponse.json({ error: 'Could not update transaction' }, { status: 500 });
  }

  if (transaction.transaction_type === 'listing_fee' && transaction.business_id) {
    const { error: businessError } = await supabase
      .from('businesses')
      .update({ submission_status: 'submitted', submitted_at: new Date().toISOString() })
      .eq('id', transaction.business_id)
      .eq('submission_status', 'payment_pending');
    if (businessError) {
      return NextResponse.json({ error: 'Payment was recorded but submission could not be queued' }, { status: 500 });
    }
  }

  return NextResponse.json({ received: true });
'@
$webhook = Replace-Once $webhook $webhookOldEnd $webhookNewEnd 'webhook paid-business fulfillment'
Write-RepoFile $webhookPath $webhook

# 4) Add a return URL that independently verifies payment (webhooks remain enabled and authoritative).
$callbackPath = '.\src\app\payments\callback\route.ts'
Write-RepoFile $callbackPath @'
import { NextRequest, NextResponse } from 'next/server';
import { createAdminClient } from '@/lib/supabase/admin';
import { getFlutterwaveConfig, verifyFlutterwavePayment } from '@/lib/payments/flutterwave';

export async function GET(request: NextRequest) {
  const url = new URL(request.url);
  const txRef = url.searchParams.get('tx_ref');
  const transactionId = url.searchParams.get('transaction_id');
  const status = url.searchParams.get('status');
  const destination = new URL('/dashboard/businesses?payment=processing', request.url);

  if (status !== 'successful' || !txRef || !transactionId) {
    destination.searchParams.set('payment', 'not-completed');
    return NextResponse.redirect(destination);
  }

  const supabase = createAdminClient();
  const { data: transaction } = await supabase
    .from('transactions')
    .select('id, gateway_id, gateway_transaction_id, amount, currency, payment_status, transaction_type, business_id')
    .eq('gateway_transaction_id', txRef)
    .maybeSingle();

  if (!transaction || transaction.payment_status === 'failed' || transaction.payment_status === 'refunded') {
    destination.searchParams.set('payment', 'not-verified');
    return NextResponse.redirect(destination);
  }

  if (transaction.payment_status !== 'successful') {
    const { data: gateway } = await supabase
      .from('payment_gateways')
      .select('country_code')
      .eq('id', transaction.gateway_id)
      .single();
    const config = gateway ? await getFlutterwaveConfig(gateway.country_code) : null;
    const verified = config && await verifyFlutterwavePayment(config, transactionId, {
      txRef,
      amount: Number(transaction.amount),
      currency: transaction.currency,
    });

    if (!verified) {
      destination.searchParams.set('payment', 'not-verified');
      return NextResponse.redirect(destination);
    }

    const { error } = await supabase
      .from('transactions')
      .update({ payment_status: 'successful' })
      .eq('id', transaction.id)
      .eq('payment_status', 'pending');
    if (error) {
      destination.searchParams.set('payment', 'verification-error');
      return NextResponse.redirect(destination);
    }
  }

  if (transaction.transaction_type === 'listing_fee' && transaction.business_id) {
    await supabase.from('businesses')
      .update({ submission_status: 'submitted', submitted_at: new Date().toISOString() })
      .eq('id', transaction.business_id)
      .eq('submission_status', 'payment_pending');
  }

  destination.searchParams.set('payment', 'received');
  return NextResponse.redirect(destination);
}
'@

# 5) Persist rejection reasons and only publish after a successful listing-fee transaction.
$adminPath = '.\src\lib\admin\actions.ts'
$admin = Read-RepoFile $adminPath
$approveOld = @'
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
'@
$approveNew = @'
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
'@
$admin = Replace-Once $admin $approveOld $approveNew 'admin approval implementation'
$rejectOld = @'
export async function rejectBusiness(businessId: string, reason: string) {
  await requireAdmin(['super_admin', 'business_moderator']);
  const supabase = await createClient();
  const { error } = await supabase.from('businesses').update({ moderation_status: 'rejected' }).eq('id', businessId);
  if (error) return { success: false, error: error.message };
  await logAudit('reject_business', 'business', businessId, { reason });
  revalidatePath('/admin/businesses');
  return { success: true };
}
'@
$rejectNew = @'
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
'@
$admin = Replace-Once $admin $rejectOld $rejectNew 'admin rejection reason persistence'
$logEnd = @'
}

export async function approveEvent(eventId: string) {
'@
$feeAction = @'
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
'@
$admin = Replace-Once $admin $logEnd $feeAction 'listing-fee admin save action'
Write-RepoFile $adminPath $admin

# 6) Make the wizard redirect to checkout and populate countries from the database.
$wizardPath = '.\src\components\business\wizard\wizard.tsx'
$wizard = Read-RepoFile $wizardPath
$wizard = Replace-Once $wizard 'export function SubmissionWizard({ draftId, categories, initialPayload, onSuccess }: {' 'export function SubmissionWizard({ draftId, categories, countries, initialPayload, onSuccess }: {' 'wizard country props'
$wizard = Replace-Once $wizard '  categories: Category[];
  initialPayload: any;' '  categories: Category[];
  countries: { code: string; name: string }[];
  initialPayload: any;' 'wizard country prop type'
$wizard = Replace-Once $wizard '    if (r.ok && r.slug) onSuccess(r.slug);' '    if (r.ok && r.paymentUrl) { window.location.assign(r.paymentUrl); return; }
    if (r.ok && r.slug) onSuccess(r.slug);' 'wizard checkout redirect'
$wizard = Replace-Once $wizard 'Submit for review' 'Continue to payment' 'wizard payment button label'
$wizard = Replace-Once $wizard '            businessName={form.step1.name}
          />' '            businessName={form.step1.name}
            countries={countries}
          />' 'wizard Step2 country pass-through'
$wizard = Replace-Once $wizard '  form, set, businessName,
}: {
  form: any; set: (v: any) => void; businessName: string;
}) {' '  form, set, businessName, countries,
}: {
  form: any; set: (v: any) => void; businessName: string;
  countries: { code: string; name: string }[];
}) {' 'wizard Step2 country signature'
$countryOld = @'
          <option value="NG">Nigeria</option>
          <option value="GH">Ghana</option>
          <option value="GB">United Kingdom</option>
          <option value="US">United States</option>
'@
$countryNew = @'
          {countries.map((country) => (
            <option key={country.code} value={country.code}>{country.name}</option>
          ))}
'@
$wizard = Replace-Once $wizard $countryOld $countryNew 'wizard dynamic country options'
Write-RepoFile $wizardPath $wizard

$newPagePath = '.\src\app\(dashboard)\dashboard\businesses\new\page.tsx'
$newPage = Read-RepoFile $newPagePath
$newPage = Replace-Once $newPage '  const { data: cats } = await supabase
    .from("business_categories").select("id,name").eq("is_active", true).order("sort_order");' '  const { data: cats } = await supabase
    .from("business_categories").select("id,name").eq("is_active", true).order("sort_order");
  const { data: countryRows } = await supabase
    .from("countries").select("code,name").eq("is_active", true).order("name");' 'submission page country query'
$newPage = Replace-Once $newPage '        categories={(cats ?? []).map((c) => ({ id: c.id, name: c.name }))}
        initialPayload=' '        categories={(cats ?? []).map((c) => ({ id: c.id, name: c.name }))}
        countries={(countryRows ?? []).map((c) => ({ code: c.code, name: c.name }))}
        initialPayload=' 'submission page country props'
Write-RepoFile $newPagePath $newPage

# 7) Replace the admin pricing placeholder with an actual country/currency fee manager.
$pricingPage = @'
import type { Metadata } from "next";
import { createClient } from "@/lib/supabase/server";
import { ListingFeeManager } from "./listing-fee-manager";

export const metadata: Metadata = { title: "Price Settings" };

export default async function Page() {
  const supabase = await createClient();
  const db = supabase as any;
  const [{ data: countries }, { data: currencies }, { data: supported }, { data: fees }] = await Promise.all([
    db.from("countries").select("code,name").eq("is_active", true).order("name"),
    db.from("currencies").select("code,name,symbol").order("code"),
    db.from("flutterwave_country_currencies").select("country_code,currency_code"),
    db.from("listing_fee_prices").select("id,country_code,currency_code,amount,is_active,updated_at").order("country_code"),
  ]);

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-3xl font-extrabold text-navy-900">Price Settings</h1>
        <p className="mt-1 text-sm text-navy-600">Configure the one-time business submission fee separately for each country. Currency choices are limited to Flutterwave country/currency combinations enabled in the platform.</p>
      </div>
      <ListingFeeManager
        countries={countries ?? []}
        currencies={currencies ?? []}
        supported={supported ?? []}
        fees={fees ?? []}
      />
    </div>
  );
}
'@
Write-RepoFile '.\src\app\(admin)\admin\pricing\page.tsx' $pricingPage

$feeManager = @'
"use client";

import { useMemo, useState, useTransition } from "react";
import { saveListingFeePrice } from "@/lib/admin/actions";
import { Button, Card } from "@/components/ui";

type Country = { code: string; name: string };
type Currency = { code: string; name: string; symbol: string };
type Supported = { country_code: string; currency_code: string };
type Fee = { id: string; country_code: string; currency_code: string; amount: number; is_active: boolean; updated_at: string };

export function ListingFeeManager({ countries, currencies, supported, fees }: {
  countries: Country[]; currencies: Currency[]; supported: Supported[]; fees: Fee[];
}) {
  const [countryCode, setCountryCode] = useState(countries[0]?.code ?? "");
  const [currencyCode, setCurrencyCode] = useState("");
  const [pending, startTransition] = useTransition();
  const [message, setMessage] = useState("");
  const allowedCurrencies = useMemo(() => {
    const codes = supported.filter((x) => x.country_code === countryCode).map((x) => x.currency_code);
    return currencies.filter((x) => codes.includes(x.code));
  }, [countryCode, currencies, supported]);

  function changeCountry(value: string) {
    setCountryCode(value);
    const first = supported.find((x) => x.country_code === value)?.currency_code ?? "";
    setCurrencyCode(first);
  }

  return (
    <div className="space-y-5">
      <Card className="p-5">
        <h2 className="text-lg font-extrabold text-navy-900">Business submission fee</h2>
        <p className="mt-1 text-sm text-navy-600">Saving a country again replaces its current fee. Existing transactions keep their original amount and currency.</p>
        <form action={(formData) => {
          setMessage("");
          startTransition(async () => {
            const result = await saveListingFeePrice(formData);
            setMessage(result.success ? "Listing fee saved." : (result.error ?? "Could not save fee."));
            if (result.success) window.location.reload();
          });
        }} className="mt-4 grid gap-3 md:grid-cols-4">
          <label className="text-sm font-semibold text-navy-800">Country
            <select name="country_code" value={countryCode} onChange={(e) => changeCountry(e.target.value)} required className="mt-1 h-11 w-full rounded-lg border border-line bg-white px-3">
              {countries.map((c) => <option key={c.code} value={c.code}>{c.name} ({c.code})</option>)}
            </select>
          </label>
          <label className="text-sm font-semibold text-navy-800">Charge currency
            <select name="currency_code" value={currencyCode} onChange={(e) => setCurrencyCode(e.target.value)} required className="mt-1 h-11 w-full rounded-lg border border-line bg-white px-3">
              {allowedCurrencies.map((c) => <option key={c.code} value={c.code}>{c.code} — {c.name}</option>)}
            </select>
          </label>
          <label className="text-sm font-semibold text-navy-800">Fee amount
            <input name="amount" type="number" min="0.01" step="0.01" required placeholder="Enter amount" className="mt-1 h-11 w-full rounded-lg border border-line px-3" />
          </label>
          <div className="flex flex-col justify-end gap-2">
            <label className="flex items-center gap-2 text-sm text-navy-700"><input name="is_active" type="checkbox" defaultChecked /> Active</label>
            <Button type="submit" disabled={pending || !countryCode || !currencyCode}>{pending ? "Saving…" : "Save country fee"}</Button>
          </div>
        </form>
        {message && <p role="status" className="mt-3 text-sm text-navy-700">{message}</p>}
        {allowedCurrencies.length === 0 && <p className="mt-3 text-sm text-amber-700">No Flutterwave collection currency is enabled for this country.</p>}
      </Card>

      <Card className="overflow-hidden">
        <div className="border-b border-line p-4"><h2 className="font-extrabold text-navy-900">Configured country fees</h2></div>
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="bg-soft text-left text-navy-700"><tr><th className="p-3">Country</th><th className="p-3">Fee</th><th className="p-3">Status</th><th className="p-3">Last updated</th></tr></thead>
            <tbody>
              {fees.map((fee) => {
                const country = countries.find((x) => x.code === fee.country_code);
                const currency = currencies.find((x) => x.code === fee.currency_code);
                return <tr key={fee.id} className="border-t border-line"><td className="p-3 font-semibold">{country?.name ?? fee.country_code}</td><td className="p-3">{currency?.symbol ?? ""}{Number(fee.amount).toLocaleString()} {fee.currency_code}</td><td className="p-3">{fee.is_active ? "Active" : "Disabled"}</td><td className="p-3 text-navy-600">{new Date(fee.updated_at).toLocaleDateString()}</td></tr>;
              })}
              {fees.length === 0 && <tr><td colSpan={4} className="p-6 text-center text-navy-600">No listing fees configured yet.</td></tr>}
            </tbody>
          </table>
        </div>
      </Card>
    </div>
  );
}
'@
Write-RepoFile '.\src\app\(admin)\admin\pricing\listing-fee-manager.tsx' $feeManager

# 8) Show the rejection reason to the business owner.
$myBusinessesPath = '.\src\app\(dashboard)\dashboard\businesses\page.tsx'
$myBusinesses = Read-RepoFile $myBusinessesPath
$myBusinesses = Replace-Once $myBusinesses '  const { data: businesses } = await supabase
    .from("businesses")
    .select("id,name,slug,verification_status,moderation_status,publication_status,created_at,logo_url")' '  const db = supabase as any;
  const { data: businesses } = await db
    .from("businesses")
    .select("id,name,slug,verification_status,moderation_status,publication_status,submission_status,rejection_reason,created_at,logo_url")' 'owner business query fields'
$myBusinesses = Replace-Once $myBusinesses '                  </div>
                </div>
              </div>
              <div className="flex gap-2 border-t border-line p-3">' '                  </div>
                </div>
              </div>
              {b.moderation_status === "rejected" && b.rejection_reason && (
                <div className="mx-4 mb-3 rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">
                  <p className="font-bold">Reason for rejection</p>
                  <p className="mt-1">{b.rejection_reason}</p>
                </div>
              )}
              <div className="flex gap-2 border-t border-line p-3">' 'owner rejection reason display'
Write-RepoFile $myBusinessesPath $myBusinesses

# 9) Improve admin queue with a real profile preview and payment state.
$adminBusinessesPage = @'
import { createClient } from '@/lib/supabase/server';
import { Building2, MapPin, CreditCard } from 'lucide-react';
import { ApproveButton, RejectButton, SuspendButton } from './actions-client';

export default async function AdminBusinessesPage() {
  const supabase = await createClient();
  const db = supabase as any;
  const { data: businesses } = await db.from('businesses')
    .select('*, profiles(full_name,email)')
    .order('created_at', { ascending: false }).limit(100);
  const ids = (businesses ?? []).map((b: any) => b.id);
  const [{ data: locations }, { data: payments }] = ids.length ? await Promise.all([
    db.from('business_locations').select('business_id,name,address_line1,city,state_region,country_code').in('business_id', ids),
    db.from('transactions').select('business_id,amount,currency,payment_status,transaction_type').in('business_id', ids).eq('transaction_type', 'listing_fee'),
  ]) : [{ data: [] }, { data: [] }];
  const locationMap = new Map((locations ?? []).map((row: any) => [row.business_id, row]));
  const paymentMap = new Map((payments ?? []).map((row: any) => [row.business_id, row]));

  return (
    <div className="space-y-6">
      <div><h1 className="text-3xl font-extrabold text-navy-900">Business Submissions</h1><p className="mt-1 text-sm text-navy-600">Preview each paid listing before approving or rejecting it. Only approved listings are published.</p></div>
      <div className="overflow-hidden rounded-xl border border-line bg-white shadow-sm">
        <div className="overflow-x-auto">
          <table className="w-full min-w-[850px]">
            <thead className="border-b border-line bg-navy-50"><tr>
              <th className="p-4 text-left font-semibold text-navy-700">Business / preview</th>
              <th className="p-4 text-left font-semibold text-navy-700">Owner</th>
              <th className="p-4 text-left font-semibold text-navy-700">Payment</th>
              <th className="p-4 text-left font-semibold text-navy-700">Review status</th>
              <th className="p-4 text-right font-semibold text-navy-700">Actions</th>
            </tr></thead>
            <tbody>
              {(businesses ?? []).map((business: any) => {
                const owner = business.profiles as any;
                const location = locationMap.get(business.id) as any;
                const payment = paymentMap.get(business.id) as any;
                return <tr key={business.id} className="border-b border-line align-top hover:bg-navy-50/60">
                  <td className="p-4">
                    <div className="flex items-start gap-3">
                      <div className="grid size-10 shrink-0 place-items-center overflow-hidden rounded-lg bg-primary-100">{business.logo_url ? <img src={business.logo_url} alt="" className="size-10 object-cover" /> : <Building2 className="size-5 text-primary-600" />}</div>
                      <div className="min-w-0">
                        <p className="font-semibold text-navy-900">{business.name}</p>
                        <p className="text-xs text-navy-600">/biz/{business.slug}</p>
                        <details className="mt-2 max-w-xl rounded-lg border border-line bg-soft p-2">
                          <summary className="cursor-pointer text-xs font-bold text-primary-700">Preview business profile</summary>
                          <div className="mt-3 space-y-2 text-sm">
                            {business.tagline && <p className="font-semibold text-navy-900">{business.tagline}</p>}
                            <p className="whitespace-pre-line text-navy-700">{business.description || 'No business description supplied.'}</p>
                            <p className="text-xs text-navy-600">{business.primary_phone || 'No phone'} {business.website ? ` · ${business.website}` : ''}</p>
                            {location && <p className="flex items-center gap-1 text-xs text-navy-600"><MapPin className="size-3" />{[location.address_line1, location.city, location.state_region, location.country_code].filter(Boolean).join(', ')}</p>}
                            {business.rejection_reason && <p className="rounded bg-red-50 p-2 text-xs text-red-800">Previous rejection: {business.rejection_reason}</p>}
                          </div>
                        </details>
                      </div>
                    </div>
                  </td>
                  <td className="p-4"><p className="text-sm text-navy-900">{owner?.full_name || 'Business owner'}</p><p className="text-xs text-navy-600">{owner?.email || ''}</p></td>
                  <td className="p-4"><span className="inline-flex items-center gap-1 text-sm"><CreditCard className="size-4" />{payment ? `${payment.amount} ${payment.currency}` : 'No listing payment'}</span><p className="mt-1 text-xs text-navy-600">{payment?.payment_status ?? 'unpaid'}</p></td>
                  <td className="p-4"><span className="rounded bg-soft px-2 py-1 text-xs font-semibold">{business.moderation_status}</span><p className="mt-1 text-xs text-navy-600">{business.submission_status}</p></td>
                  <td className="p-4"><div className="flex justify-end gap-2">
                    {business.moderation_status === 'pending_review' && business.submission_status === 'submitted' && payment?.payment_status === 'successful' && <><ApproveButton businessId={business.id} /><RejectButton businessId={business.id} /></>}
                    {business.moderation_status === 'pending_review' && (!payment || payment.payment_status !== 'successful') && <span className="text-xs text-amber-700">Awaiting payment</span>}
                    {business.moderation_status === 'approved' && <SuspendButton businessId={business.id} />}
                  </div></td>
                </tr>;
              })}
              {(!businesses || businesses.length === 0) && <tr><td colSpan={5} className="p-8 text-center text-sm text-navy-600">No business submissions yet.</td></tr>}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
'@
Write-RepoFile '.\src\app\(admin)\admin\businesses\page.tsx' $adminBusinessesPage

Write-Host "Paid business submission files updated. Backups use the suffix .before-paid-submissions."
Write-Host "NEXT: run npm run typecheck, then npm run build. Do not deploy until both pass."
