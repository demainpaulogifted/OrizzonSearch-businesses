$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path

function Save-File {
  param([string]$rel, [string]$content)
  $path = Join-Path $root $rel
  $dir = Split-Path $path -Parent
  if (!(Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "created $rel"
}

# --- Migration: Advertising ---
Save-File "supabase/migrations/20261215000014_advertising.sql" @'
-- Phase 4: Advertising infrastructure
create table ad_campaigns (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  advertiser_id uuid references auth.users(id) on delete cascade,
  headline text not null,
  description text,
  image_url text,
  video_url text,
  cta_text text,
  destination_url text not null,
  start_date timestamptz not null,
  end_date timestamptz not null,
  status text not null default 'draft' check (status in ('draft','scheduled','active','paused','expired')),
  budget numeric(12,2),
  priority integer default 1,
  frequency_cap integer default 5,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table ad_targeting (
  campaign_id uuid references ad_campaigns(id) on delete cascade,
  target_type text not null check (target_type in ('country','state','city','radius','category','search','event_category','page_type')),
  target_value text not null,
  primary key (campaign_id, target_type, target_value)
);

create table ad_impressions (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid references ad_campaigns(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  page_type text,
  placement text,
  impression_time timestamptz default now()
);

create table ad_clicks (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid references ad_campaigns(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  click_time timestamptz default now()
);

create table ad_placements (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  page_type text not null,
  placement_type text not null,
  max_ads integer default 1,
  created_at timestamptz default now()
);

insert into ad_placements (name, page_type, placement_type, max_ads) values
  ('homepage_top', 'homepage', 'banner', 1),
  ('homepage_between', 'homepage', 'inline', 2),
  ('search_feed', 'search', 'native', 5),
  ('business_profile_sidebar', 'business_profile', 'sidebar', 1),
  ('mobile_anchor', 'mobile', 'anchor', 1);

-- RLS
alter table ad_campaigns enable row level security;
alter table ad_targeting enable row level security;
alter table ad_impressions enable row level security;
alter table ad_clicks enable row level security;

create policy "Users can view own campaigns" on ad_campaigns for select using (advertiser_id = auth.uid() or is_admin());
create policy "Users can create own campaigns" on ad_campaigns for insert with check (advertiser_id = auth.uid());
create policy "Users can update own campaigns" on ad_campaigns for update using (advertiser_id = auth.uid() or is_admin());
create policy "Admin can manage all campaigns" on ad_campaigns for all using (is_admin());

create policy "Targeting viewable by campaign owner" on ad_targeting for select using (exists (select 1 from ad_campaigns where id = campaign_id and (advertiser_id = auth.uid() or is_admin())));
create policy "Targeting manageable by campaign owner" on ad_targeting for all using (exists (select 1 from ad_campaigns where id = campaign_id and (advertiser_id = auth.uid() or is_admin())));

create policy "Impressions insertable" on ad_impressions for insert with check (true);
create policy "Impressions viewable by campaign owner" on ad_impressions for select using (exists (select 1 from ad_campaigns where id = campaign_id and (advertiser_id = auth.uid() or is_admin())));

create policy "Clicks insertable" on ad_clicks for insert with check (true);
create policy "Clicks viewable by campaign owner" on ad_clicks for select using (exists (select 1 from ad_campaigns where id = campaign_id and (advertiser_id = auth.uid() or is_admin())));

-- Indexes
create index ad_campaigns_status_idx on ad_campaigns(status, start_date, end_date);
create index ad_impressions_campaign_time_idx on ad_impressions(campaign_id, impression_time);
create index ad_clicks_campaign_time_idx on ad_clicks(campaign_id, click_time);

-- Function to check if user has competitor-ad protection
create or replace function has_competitor_protection(business_id uuid)
returns boolean as $$
  select exists (
    select 1 from subscription_locations sl
    join subscriptions s on s.id = sl.subscription_id
    join plans p on p.id = s.plan_id
    where sl.business_id = business_id
      and s.status = 'active'
      and s.end_date > now()
      and p.tier in ('featured', 'growth', 'scaling')
  );
$$ language sql security definer;
'@

# --- Migration: Payment Infrastructure ---
Save-File "supabase/migrations/20261215000015_payments.sql" @'
-- Phase 4: Payment infrastructure
create table payment_gateways (
  id uuid primary key default gen_random_uuid(),
  provider text not null check (provider in ('paystack','flutterwave','stripe','paypal')),
  country_code text not null,
  is_enabled boolean default false,
  created_at timestamptz default now()
);

create table payment_credentials (
  id uuid primary key default gen_random_uuid(),
  gateway_id uuid references payment_gateways(id) on delete cascade,
  credential_type text not null check (credential_type in ('public_key','secret_key','webhook_secret')),
  encrypted_value text not null,
  created_at timestamptz default now(),
  unique(gateway_id, credential_type)
);

create table transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  business_id uuid references businesses(id) on delete cascade,
  business_location_id uuid references business_locations(id) on delete cascade,
  event_id uuid references events(id) on delete cascade,
  transaction_type text not null check (transaction_type in ('listing_fee','subscription','upgrade','promotion','featured_event','advertising')),
  related_id uuid, -- plan_id, promotion_id, campaign_id, etc.
  gateway_id uuid references payment_gateways(id),
  gateway_transaction_id text,
  amount numeric(12,2) not null,
  currency text not null,
  payment_status text not null default 'pending' check (payment_status in ('pending','successful','failed','refunded')),
  metadata jsonb,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table webhook_logs (
  id uuid primary key default gen_random_uuid(),
  gateway_id uuid references payment_gateways(id),
  event_type text not null,
  payload jsonb,
  signature_valid boolean,
  processed boolean default false,
  received_at timestamptz default now()
);

-- RLS
alter table payment_gateways enable row level security;
alter table payment_credentials enable row level security;
alter table transactions enable row level security;
alter table webhook_logs enable row level security;

create policy "Admin can manage gateways" on payment_gateways for all using (is_admin());
create policy "Users can view enabled gateways" on payment_gateways for select using (is_enabled);

create policy "Admin can manage credentials" on payment_credentials for all using (is_admin());
create policy "Users cannot view credentials" on payment_credentials for select using (false);

create policy "Users can view own transactions" on transactions for select using (user_id = auth.uid() or is_admin());
create policy "Users can create own transactions" on transactions for insert with check (user_id = auth.uid());
create policy "Admin can manage all transactions" on transactions for all using (is_admin());

create policy "Admin can view webhook logs" on webhook_logs for all using (is_admin());

-- Indexes
create index transactions_user_status_idx on transactions(user_id, payment_status);
create index transactions_business_idx on transactions(business_id, payment_status);
create index transactions_gateway_txn_idx on transactions(gateway_id, gateway_transaction_id);
'@

# --- Migration: Discounts and Price History ---
Save-File "supabase/migrations/20261215000016_discounts.sql" @'
-- Phase 4: Discounts and price history
create table price_history (
  id uuid primary key default gen_random_uuid(),
  priceable_type text not null check (priceable_type in ('plan','promotion','ad_placement')),
  priceable_id uuid not null,
  price numeric(12,2) not null,
  currency text not null,
  effective_from timestamptz not null,
  effective_to timestamptz,
  created_at timestamptz default now(),
  unique(priceable_type, priceable_id, effective_from)
);

create table discounts (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  code text unique,
  discount_type text not null check (discount_type in ('percentage','fixed')),
  discount_value numeric(12,2) not null,
  country_code text,
  currency text,
  eligible_product text check (eligible_product in ('plan','promotion','advertising','all')),
  start_date timestamptz not null,
  end_date timestamptz not null,
  usage_limit integer,
  used_count integer default 0,
  is_active boolean default true,
  created_at timestamptz default now()
);

create table discount_usage (
  id uuid primary key default gen_random_uuid(),
  discount_id uuid references discounts(id) on delete cascade,
  transaction_id uuid references transactions(id) on delete cascade,
  user_id uuid references auth.users(id) on delete cascade,
  used_at timestamptz default now()
);

-- RLS
alter table price_history enable row level security;
alter table discounts enable row level security;
alter table discount_usage enable row level security;

create policy "Users can view price history" on price_history for select using (true);
create policy "Admin can manage price history" on price_history for all using (is_admin());

create policy "Users can view active discounts" on discounts for select using (is_active and start_date <= now() and end_date >= now());
create policy "Admin can manage discounts" on discounts for all using (is_admin());

create policy "Users can view own discount usage" on discount_usage for select using (user_id = auth.uid() or is_admin());
create policy "Users can create own discount usage" on discount_usage for insert with check (user_id = auth.uid());

-- Indexes
create index price_history_type_id_idx on price_history(priceable_type, priceable_id, effective_from);
create index discounts_code_idx on discounts(code) where code is not null;
create index discounts_active_dates_idx on discounts(is_active, start_date, end_date);
'@

# --- Lib: Encryption Utility ---
Save-File "src/lib/encryption.ts" @'
import { createCipheriv, createDecipheriv, randomBytes } from 'crypto';

const ENCRYPTION_KEY = process.env.PAYMENT_CREDENTIALS_ENCRYPTION_KEY;
const ALGORITHM = 'aes-256-gcm';

if (!ENCRYPTION_KEY) {
  throw new Error('PAYMENT_CREDENTIALS_ENCRYPTION_KEY is not set');
}

export function encrypt(text: string): string {
  const iv = randomBytes(12);
  const cipher = createCipheriv(ALGORITHM, Buffer.from(ENCRYPTION_KEY, 'hex'), iv);
  let encrypted = cipher.update(text, 'utf8', 'hex');
  encrypted += cipher.final('hex');
  const authTag = cipher.getAuthTag();
  return `${iv.toString('hex')}:${authTag.toString('hex')}:${encrypted}`;
}

export function decrypt(encryptedText: string): string {
  const [ivHex, authTagHex, encrypted] = encryptedText.split(':');
  const iv = Buffer.from(ivHex, 'hex');
  const authTag = Buffer.from(authTagHex, 'hex');
  const decipher = createDecipheriv(ALGORITHM, Buffer.from(ENCRYPTION_KEY, 'hex'), iv);
  decipher.setAuthTag(authTag);
  let decrypted = decipher.update(encrypted, 'hex', 'utf8');
  decrypted += decipher.final('utf8');
  return decrypted;
}
'@

# --- Lib: Price Calculation ---
Save-File "src/lib/pricing.ts" @'
import { createClient } from '@/lib/supabase/server';

export type PriceableType = 'plan' | 'promotion' | 'ad_placement';

export interface PriceCalculation {
  basePrice: number;
  discount: number;
  finalPrice: number;
  currency: string;
  discountId?: string;
  discountCode?: string;
}

export async function calculatePrice(
  priceableType: PriceableType,
  priceableId: string,
  country: string,
  currency: string,
  discountCode?: string
): Promise<PriceCalculation> {
  const supabase = await createClient();

  // Get current price from price_history
  const { data: priceHistory, error: priceError } = await supabase
    .from('price_history')
    .select('price, currency')
    .eq('priceable_type', priceableType)
    .eq('priceable_id', priceableId)
    .lte('effective_from', new Date().toISOString())
    .or(`effective_to.is.null,effective_to.gte.${new Date().toISOString()}`)
    .order('effective_from', { ascending: false })
    .limit(1)
    .single();

  if (priceError || !priceHistory) {
    throw new Error(`Price not found for ${priceableType} ${priceableId}`);
  }

  const basePrice = Number(priceHistory.price);
  let discount = 0;
  let discountId: string | undefined;
  let discountCodeUsed: string | undefined;

  // Apply discount if code provided
  if (discountCode) {
    const { data: discountData, error: discountError } = await supabase
      .from('discounts')
      .select('*')
      .eq('code', discountCode)
      .eq('is_active', true)
      .lte('start_date', new Date().toISOString())
      .gte('end_date', new Date().toISOString())
      .or(`country_code.is.null,country_code.eq.${country}`)
      .or(`currency.is.null,currency.eq.${currency}`)
      .or(`eligible_product.eq.all,eligible_product.eq.${priceableType}`)
      .or(`usage_limit.is.null,used_count.lt.usage_limit`)
      .single();

    if (!discountError && discountData) {
      discountId = discountData.id;
      discountCodeUsed = discountData.code;

      if (discountData.discount_type === 'percentage') {
        discount = (basePrice * Number(discountData.discount_value)) / 100;
      } else {
        discount = Number(discountData.discount_value);
      }
    }
  }

  const finalPrice = Math.max(0, basePrice - discount);

  return {
    basePrice,
    discount,
    finalPrice,
    currency: priceHistory.currency,
    discountId,
    discountCode: discountCodeUsed,
  };
}

export async function recordPriceHistory(
  priceableType: PriceableType,
  priceableId: string,
  price: number,
  currency: string,
  effectiveFrom: Date
): Promise<void> {
  const supabase = await createClient();
  await supabase.from('price_history').insert({
    priceable_type: priceableType,
    priceable_id: priceableId,
    price,
    currency,
    effective_from: effectiveFrom.toISOString(),
  });
}
'@

# --- Lib: Payment Adapters ---
Save-File "src/lib/payments/paystack.ts" @'
import { createClient } from '@/lib/supabase/server';
import { decrypt } from '@/lib/encryption';

export interface PaystackConfig {
  publicKey: string;
  secretKey: string;
  webhookSecret: string;
}

export async function getPaystackConfig(countryCode: string): Promise<PaystackConfig | null> {
  const supabase = await createClient();

  const { data: gateway, error: gatewayError } = await supabase
    .from('payment_gateways')
    .select('id')
    .eq('provider', 'paystack')
    .eq('country_code', countryCode)
    .eq('is_enabled', true)
    .single();

  if (gatewayError || !gateway) return null;

  const { data: credentials, error: credError } = await supabase
    .from('payment_credentials')
    .select('credential_type, encrypted_value')
    .eq('gateway_id', gateway.id);

  if (credError || !credentials) return null;

  const config: Partial<PaystackConfig> = {};
  for (const cred of credentials) {
    const decrypted = decrypt(cred.encrypted_value);
    if (cred.credential_type === 'public_key') config.publicKey = decrypted;
    if (cred.credential_type === 'secret_key') config.secretKey = decrypted;
    if (cred.credential_type === 'webhook_secret') config.webhookSecret = decrypted;
  }

  if (!config.publicKey || !config.secretKey || !config.webhookSecret) return null;
  return config as PaystackConfig;
}

export async function initializePaystackPayment(
  config: PaystackConfig,
  amount: number,
  currency: string,
  email: string,
  reference: string
): Promise<{ authorization_url: string; access_code: string }> {
  const response = await fetch('https://api.paystack.co/transaction/initialize', {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${config.secretKey}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      amount: amount * 100, // Paystack expects amount in kobo/cents
      currency,
      email,
      reference,
    }),
  });

  if (!response.ok) {
    throw new Error(`Paystack initialization failed: ${response.statusText}`);
  }

  const data = await response.json();
  return data.data;
}

export async function verifyPaystackPayment(
  config: PaystackConfig,
  reference: string
): Promise<boolean> {
  const response = await fetch(`https://api.paystack.co/transaction/verify/${reference}`, {
    headers: { 'Authorization': `Bearer ${config.secretKey}` },
  });

  if (!response.ok) return false;
  const data = await response.json();
  return data.data.status === 'success';
}

export function verifyPaystackWebhook(
  config: PaystackConfig,
  payload: string,
  signature: string
): boolean {
  const crypto = require('crypto');
  const hash = crypto
    .createHmac('sha512', config.webhookSecret)
    .update(payload)
    .digest('hex');
  return hash === signature;
}
'@

Save-File "src/lib/payments/flutterwave.ts" @'
import { createClient } from '@/lib/supabase/server';
import { decrypt } from '@/lib/encryption';

export interface FlutterwaveConfig {
  publicKey: string;
  secretKey: string;
  webhookSecret: string;
}

export async function getFlutterwaveConfig(countryCode: string): Promise<FlutterwaveConfig | null> {
  const supabase = await createClient();

  const { data: gateway, error: gatewayError } = await supabase
    .from('payment_gateways')
    .select('id')
    .eq('provider', 'flutterwave')
    .eq('country_code', countryCode)
    .eq('is_enabled', true)
    .single();

  if (gatewayError || !gateway) return null;

  const { data: credentials, error: credError } = await supabase
    .from('payment_credentials')
    .select('credential_type, encrypted_value')
    .eq('gateway_id', gateway.id);

  if (credError || !credentials) return null;

  const config: Partial<FlutterwaveConfig> = {};
  for (const cred of credentials) {
    const decrypted = decrypt(cred.encrypted_value);
    if (cred.credential_type === 'public_key') config.publicKey = decrypted;
    if (cred.credential_type === 'secret_key') config.secretKey = decrypted;
    if (cred.credential_type === 'webhook_secret') config.webhookSecret = decrypted;
  }

  if (!config.publicKey || !config.secretKey || !config.webhookSecret) return null;
  return config as FlutterwaveConfig;
}

export async function initializeFlutterwavePayment(
  config: FlutterwaveConfig,
  amount: number,
  currency: string,
  email: string,
  txRef: string
): Promise<{ link: string }> {
  const response = await fetch('https://api.flutterwave.com/v3/payments', {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${config.secretKey}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      tx_ref: txRef,
      amount,
      currency,
      redirect_url: `${process.env.NEXT_PUBLIC_SITE_URL}/payments/callback`,
      customer: { email },
    }),
  });

  if (!response.ok) {
    throw new Error(`Flutterwave initialization failed: ${response.statusText}`);
  }

  const data = await response.json();
  return data.data;
}

export async function verifyFlutterwavePayment(
  config: FlutterwaveConfig,
  transactionId: string
): Promise<boolean> {
  const response = await fetch(`https://api.flutterwave.com/v3/transactions/${transactionId}/verify`, {
    headers: { 'Authorization': `Bearer ${config.secretKey}` },
  });

  if (!response.ok) return false;
  const data = await response.json();
  return data.data.status === 'successful';
}

export function verifyFlutterwaveWebhook(
  config: FlutterwaveConfig,
  payload: string,
  signature: string
): boolean {
  const crypto = require('crypto');
  const hash = crypto
    .createHmac('sha256', config.webhookSecret)
    .update(payload)
    .digest('hex');
  return hash === signature;
}
'@

Save-File "src/lib/payments/stripe.ts" @'
import { createClient } from '@/lib/supabase/server';
import { decrypt } from '@/lib/encryption';

export interface StripeConfig {
  publishableKey: string;
  secretKey: string;
  webhookSecret: string;
}

export async function getStripeConfig(countryCode: string): Promise<StripeConfig | null> {
  const supabase = await createClient();

  const { data: gateway, error: gatewayError } = await supabase
    .from('payment_gateways')
    .select('id')
    .eq('provider', 'stripe')
    .eq('country_code', countryCode)
    .eq('is_enabled', true)
    .single();

  if (gatewayError || !gateway) return null;

  const { data: credentials, error: credError } = await supabase
    .from('payment_credentials')
    .select('credential_type, encrypted_value')
    .eq('gateway_id', gateway.id);

  if (credError || !credentials) return null;

  const config: Partial<StripeConfig> = {};
  for (const cred of credentials) {
    const decrypted = decrypt(cred.encrypted_value);
    if (cred.credential_type === 'public_key') config.publishableKey = decrypted;
    if (cred.credential_type === 'secret_key') config.secretKey = decrypted;
    if (cred.credential_type === 'webhook_secret') config.webhookSecret = decrypted;
  }

  if (!config.publishableKey || !config.secretKey || !config.webhookSecret) return null;
  return config as StripeConfig;
}

export async function initializeStripePayment(
  config: StripeConfig,
  amount: number,
  currency: string,
  email: string,
  metadata: Record<string, string>
): Promise<{ sessionId: string; url: string }> {
  const Stripe = require('stripe');
  const stripe = new Stripe(config.secretKey);

  const session = await stripe.checkout.sessions.create({
    payment_method_types: ['card'],
    line_items: [{
      price_data: {
        currency,
        product_data: { name: 'OrizzonSearch Business' },
        unit_amount: amount * 100, // Stripe expects cents
      },
      quantity: 1,
    }],
    mode: 'payment',
    success_url: `${process.env.NEXT_PUBLIC_SITE_URL}/payments/success?session_id={CHECKOUT_SESSION_ID}`,
    cancel_url: `${process.env.NEXT_PUBLIC_SITE_URL}/payments/cancel`,
    customer_email: email,
    metadata,
  });

  return { sessionId: session.id, url: session.url };
}

export async function verifyStripePayment(
  config: StripeConfig,
  sessionId: string
): Promise<boolean> {
  const Stripe = require('stripe');
  const stripe = new Stripe(config.secretKey);

  const session = await stripe.checkout.sessions.retrieve(sessionId);
  return session.payment_status === 'paid';
}

export async function verifyStripeWebhook(
  config: StripeConfig,
  payload: string,
  signature: string
): Promise<{ type: string; data: any } | null> {
  const Stripe = require('stripe');
  const stripe = new Stripe(config.secretKey);

  try {
    const event = stripe.webhooks.constructEvent(payload, signature, config.webhookSecret);
    return { type: event.type, data: event.data };
  } catch (err) {
    return null;
  }
}
'@

Save-File "src/lib/payments/paypal.ts" @'
import { createClient } from '@/lib/supabase/server';
import { decrypt } from '@/lib/encryption';

export interface PayPalConfig {
  clientId: string;
  clientSecret: string;
  environment: 'sandbox' | 'live';
}

export async function getPayPalConfig(countryCode: string): Promise<PayPalConfig | null> {
  const supabase = await createClient();

  const { data: gateway, error: gatewayError } = await supabase
    .from('payment_gateways')
    .select('id')
    .eq('provider', 'paypal')
    .eq('country_code', countryCode)
    .eq('is_enabled', true)
    .single();

  if (gatewayError || !gateway) return null;

  const { data: credentials, error: credError } = await supabase
    .from('payment_credentials')
    .select('credential_type, encrypted_value')
    .eq('gateway_id', gateway.id);

  if (credError || !credentials) return null;

  const config: Partial<PayPalConfig> = { environment: 'live' };
  for (const cred of credentials) {
    const decrypted = decrypt(cred.encrypted_value);
    if (cred.credential_type === 'public_key') config.clientId = decrypted;
    if (cred.credential_type === 'secret_key') config.clientSecret = decrypted;
  }

  if (!config.clientId || !config.clientSecret) return null;
  return config as PayPalConfig;
}

async function getPayPalAccessToken(config: PayPalConfig): Promise<string> {
  const baseUrl = config.environment === 'sandbox'
    ? 'https://api-m.sandbox.paypal.com'
    : 'https://api-m.paypal.com';

  const auth = Buffer.from(`${config.clientId}:${config.clientSecret}`).toString('base64');
  const response = await fetch(`${baseUrl}/v1/oauth2/token`, {
    method: 'POST',
    headers: {
      'Authorization': `Basic ${auth}`,
      'Content-Type': 'application/x-www-form-urlencoded',
    },
    body: 'grant_type=client_credentials',
  });

  if (!response.ok) throw new Error('Failed to get PayPal access token');
  const data = await response.json();
  return data.access_token;
}

export async function initializePayPalPayment(
  config: PayPalConfig,
  amount: number,
  currency: string,
  description: string
): Promise<{ approvalUrl: string; orderId: string }> {
  const baseUrl = config.environment === 'sandbox'
    ? 'https://api-m.sandbox.paypal.com'
    : 'https://api-m.paypal.com';

  const accessToken = await getPayPalAccessToken(config);

  const response = await fetch(`${baseUrl}/v2/checkout/orders`, {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${accessToken}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      intent: 'CAPTURE',
      purchase_units: [{
        amount: { currency_code: currency, value: amount.toFixed(2) },
        description,
      }],
      application_context: {
        return_url: `${process.env.NEXT_PUBLIC_SITE_URL}/payments/success`,
        cancel_url: `${process.env.NEXT_PUBLIC_SITE_URL}/payments/cancel`,
      },
    }),
  });

  if (!response.ok) throw new Error('PayPal order creation failed');
  const data = await response.json();
  const approvalLink = data.links.find((l: any) => l.rel === 'approve');
  return { approvalUrl: approvalLink.href, orderId: data.id };
}

export async function verifyPayPalPayment(
  config: PayPalConfig,
  orderId: string
): Promise<boolean> {
  const baseUrl = config.environment === 'sandbox'
    ? 'https://api-m.sandbox.paypal.com'
    : 'https://api-m.paypal.com';

  const accessToken = await getPayPalAccessToken(config);

  const response = await fetch(`${baseUrl}/v2/checkout/orders/${orderId}/capture`, {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${accessToken}`,
      'Content-Type': 'application/json',
    },
  });

  if (!response.ok) return false;
  const data = await response.json();
  return data.status === 'COMPLETED';
}
'@

# --- Lib: Ad Resolution ---
Save-File "src/lib/advertising.ts" @'
import { createClient } from '@/lib/supabase/server';

export interface AdSlot {
  campaignId: string;
  headline: string;
  description?: string;
  imageUrl?: string;
  ctaText?: string;
  destinationUrl: string;
}

export async function resolveAds(
  placement: string,
  context: {
    country?: string;
    state?: string;
    city?: string;
    category?: string;
    searchQuery?: string;
    businessId?: string;
  }
): Promise<AdSlot[]> {
  const supabase = await createClient();

  // Check if business has competitor protection
  if (context.businessId) {
    const { data: hasProtection } = await supabase.rpc('has_competitor_protection', {
      business_id: context.businessId,
    });

    if (hasProtection) {
      return []; // No competing ads
    }
  }

  // Get active campaigns for this placement
  const { data: campaigns, error } = await supabase
    .from('ad_campaigns')
    .select(`
      id,
      headline,
      description,
      image_url,
      cta_text,
      destination_url,
      priority,
      frequency_cap
    `)
    .eq('status', 'active')
    .lte('start_date', new Date().toISOString())
    .gte('end_date', new Date().toISOString())
    .order('priority', { ascending: false })
    .limit(10);

  if (error || !campaigns) return [];

  // Filter by targeting
  const filtered: AdSlot[] = [];

  for (const campaign of campaigns) {
    const { data: targeting, error: targetError } = await supabase
      .from('ad_targeting')
      .select('target_type, target_value')
      .eq('campaign_id', campaign.id);

    if (targetError || !targeting) continue;

    let matches = true;

    for (const target of targeting) {
      if (target.target_type === 'country' && context.country && target.target_value !== context.country) {
        matches = false;
        break;
      }
      if (target.target_type === 'state' && context.state && target.target_value !== context.state) {
        matches = false;
        break;
      }
      if (target.target_type === 'city' && context.city && target.target_value !== context.city) {
        matches = false;
        break;
      }
      if (target.target_type === 'category' && context.category && target.target_value !== context.category) {
        matches = false;
        break;
      }
      if (target.target_type === 'search' && context.searchQuery && !context.searchQuery.toLowerCase().includes(target.target_value.toLowerCase())) {
        matches = false;
        break;
      }
    }

    if (matches) {
      filtered.push({
        campaignId: campaign.id,
        headline: campaign.headline,
        description: campaign.description,
        imageUrl: campaign.image_url,
        ctaText: campaign.cta_text,
        destinationUrl: campaign.destination_url,
      });
    }
  }

  return filtered.slice(0, 3); // Max 3 ads per slot
}

export async function trackImpression(campaignId: string, pageType: string, placement: string): Promise<void> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();

  await supabase.from('ad_impressions').insert({
    campaign_id: campaignId,
    user_id: user?.id || null,
    page_type: pageType,
    placement,
  });
}

export async function trackClick(campaignId: string): Promise<void> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();

  await supabase.from('ad_clicks').insert({
    campaign_id: campaignId,
    user_id: user?.id || null,
  });
}
'@

# --- Server Actions: Campaign Management ---
Save-File "src/app/(admin)/admin/advertising/actions.ts" @'
'use server';

import { createClient } from '@/lib/supabase/server';
import { revalidatePath } from 'next/cache';

export async function createCampaign(formData: FormData): Promise<{ success: boolean; error?: string }> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();

  if (!user) return { success: false, error: 'Unauthorized' };

  const name = formData.get('name') as string;
  const headline = formData.get('headline') as string;
  const description = formData.get('description') as string;
  const imageUrl = formData.get('imageUrl') as string;
  const videoUrl = formData.get('videoUrl') as string;
  const ctaText = formData.get('ctaText') as string;
  const destinationUrl = formData.get('destinationUrl') as string;
  const startDate = formData.get('startDate') as string;
  const endDate = formData.get('endDate') as string;
  const budget = formData.get('budget') as string;

  const { data, error } = await supabase
    .from('ad_campaigns')
    .insert({
      name,
      advertiser_id: user.id,
      headline,
      description,
      image_url: imageUrl,
      video_url: videoUrl,
      cta_text: ctaText,
      destination_url: destinationUrl,
      start_date: startDate,
      end_date: endDate,
      budget: budget ? parseFloat(budget) : null,
      status: 'draft',
    })
    .select()
    .single();

  if (error) return { success: false, error: error.message };

  revalidatePath('/admin/advertising');
  return { success: true };
}

export async function updateCampaignStatus(
  campaignId: string,
  status: 'draft' | 'scheduled' | 'active' | 'paused' | 'expired'
): Promise<{ success: boolean; error?: string }> {
  const supabase = await createClient();

  const { error } = await supabase
    .from('ad_campaigns')
    .update({ status })
    .eq('id', campaignId);

  if (error) return { success: false, error: error.message };

  revalidatePath('/admin/advertising');
  return { success: true };
}

export async function addCampaignTargeting(
  campaignId: string,
  targetType: string,
  targetValue: string
): Promise<{ success: boolean; error?: string }> {
  const supabase = await createClient();

  const { error } = await supabase
    .from('ad_targeting')
    .insert({
      campaign_id: campaignId,
      target_type: targetType,
      target_value: targetValue,
    });

  if (error) return { success: false, error: error.message };

  revalidatePath('/admin/advertising');
  return { success: true };
}

export async function removeCampaignTargeting(
  campaignId: string,
  targetType: string,
  targetValue: string
): Promise<{ success: boolean; error?: string }> {
  const supabase = await createClient();

  const { error } = await supabase
    .from('ad_targeting')
    .delete()
    .eq('campaign_id', campaignId)
    .eq('target_type', targetType)
    .eq('target_value', targetValue);

  if (error) return { success: false, error: error.message };

  revalidatePath('/admin/advertising');
  return { success: true };
}
'@

# --- Server Actions: Payment Processing ---
Save-File "src/lib/payments/actions.ts" @'
'use server';

import { createClient } from '@/lib/supabase/server';
import { calculatePrice } from '@/lib/pricing';
import { getPaystackConfig, initializePaystackPayment } from './paystack';
import { getFlutterwaveConfig, initializeFlutterwavePayment } from './flutterwave';
import { getStripeConfig, initializeStripePayment } from './stripe';
import { getPayPalConfig, initializePayPalPayment } from './paypal';
import { randomUUID } from 'crypto';

export async function initiatePayment(
  transactionType: string,
  priceableType: 'plan' | 'promotion' | 'ad_placement',
  priceableId: string,
  country: string,
  currency: string,
  gateway: string,
  discountCode?: string,
  metadata?: Record<string, string>
): Promise<{ success: boolean; paymentUrl?: string; error?: string }> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();

  if (!user) return { success: false, error: 'Unauthorized' };

  // Calculate price on backend (never trust client amounts)
  let pricing;
  try {
    pricing = await calculatePrice(priceableType, priceableId, country, currency, discountCode);
  } catch (err: any) {
    return { success: false, error: err.message };
  }

  // Get gateway config
  let paymentUrl: string;
  let gatewayTxnId: string;

  if (gateway === 'paystack') {
    const config = await getPaystackConfig(country);
    if (!config) return { success: false, error: 'Paystack not configured for this country' };

    const reference = `ORZ_${randomUUID()}`;
    const result = await initializePaystackPayment(
      config,
      pricing.finalPrice,
      pricing.currency,
      user.email!,
      reference
    );
    paymentUrl = result.authorization_url;
    gatewayTxnId = reference;
  } else if (gateway === 'flutterwave') {
    const config = await getFlutterwaveConfig(country);
    if (!config) return { success: false, error: 'Flutterwave not configured for this country' };

    const txRef = `ORZ_${randomUUID()}`;
    const result = await initializeFlutterwavePayment(
      config,
      pricing.finalPrice,
      pricing.currency,
      user.email!,
      txRef
    );
    paymentUrl = result.link;
    gatewayTxnId = txRef;
  } else if (gateway === 'stripe') {
    const config = await getStripeConfig(country);
    if (!config) return { success: false, error: 'Stripe not configured for this country' };

    const result = await initializeStripePayment(
      config,
      pricing.finalPrice,
      pricing.currency,
      user.email!,
      metadata || {}
    );
    paymentUrl = result.url;
    gatewayTxnId = result.sessionId;
  } else if (gateway === 'paypal') {
    const config = await getPayPalConfig(country);
    if (!config) return { success: false, error: 'PayPal not configured for this country' };

    const result = await initializePayPalPayment(
      config,
      pricing.finalPrice,
      pricing.currency,
      `OrizzonSearch Business - ${transactionType}`
    );
    paymentUrl = result.approvalUrl;
    gatewayTxnId = result.orderId;
  } else {
    return { success: false, error: 'Unsupported payment gateway' };
  }

  // Create pending transaction
  const { data: gatewayData } = await supabase
    .from('payment_gateways')
    .select('id')
    .eq('provider', gateway)
    .eq('country_code', country)
    .single();

  await supabase.from('transactions').insert({
    user_id: user.id,
    transaction_type: transactionType,
    related_id: priceableId,
    gateway_id: gatewayData?.id,
    gateway_transaction_id: gatewayTxnId,
    amount: pricing.finalPrice,
    currency: pricing.currency,
    payment_status: 'pending',
    metadata: {
      ...metadata,
      basePrice: pricing.basePrice,
      discount: pricing.discount,
      discountId: pricing.discountId,
    },
  });

  return { success: true, paymentUrl };
}
'@

# --- Webhook Handlers ---
Save-File "src/app/api/webhooks/paystack/route.ts" @'
import { NextRequest, NextResponse } from 'next/server';
import { createClient } from '@/lib/supabase/server';
import { getPaystackConfig, verifyPaystackWebhook, verifyPaystackPayment } from '@/lib/payments/paystack';

export async function POST(request: NextRequest) {
  const payload = await request.text();
  const signature = request.headers.get('x-paystack-signature');

  if (!signature) {
    return NextResponse.json({ error: 'Missing signature' }, { status: 400 });
  }

  const body = JSON.parse(payload);
  const countryCode = body.data?.metadata?.country || 'NG';

  const config = await getPaystackConfig(countryCode);
  if (!config) {
    return NextResponse.json({ error: 'Gateway not configured' }, { status: 500 });
  }

  if (!verifyPaystackWebhook(config, payload, signature)) {
    return NextResponse.json({ error: 'Invalid signature' }, { status: 400 });
  }

  const supabase = await createClient();

  // Log webhook
  await supabase.from('webhook_logs').insert({
    gateway_id: (await supabase.from('payment_gateways').select('id').eq('provider', 'paystack').eq('country_code', countryCode).single()).data?.id,
    event_type: body.event,
    payload: body,
    signature_valid: true,
  });

  if (body.event === 'charge.success') {
    const reference = body.data.reference;
    const verified = await verifyPaystackPayment(config, reference);

    if (verified) {
      await supabase
        .from('transactions')
        .update({ payment_status: 'successful' })
        .eq('gateway_transaction_id', reference);
    }
  }

  return NextResponse.json({ received: true });
}
'@

Save-File "src/app/api/webhooks/flutterwave/route.ts" @'
import { NextRequest, NextResponse } from 'next/server';
import { createClient } from '@/lib/supabase/server';
import { getFlutterwaveConfig, verifyFlutterwaveWebhook, verifyFlutterwavePayment } from '@/lib/payments/flutterwave';

export async function POST(request: NextRequest) {
  const payload = await request.text();
  const signature = request.headers.get('verif-hash');

  if (!signature) {
    return NextResponse.json({ error: 'Missing signature' }, { status: 400 });
  }

  const body = JSON.parse(payload);
  const countryCode = body.data?.meta?.country || 'NG';

  const config = await getFlutterwaveConfig(countryCode);
  if (!config) {
    return NextResponse.json({ error: 'Gateway not configured' }, { status: 500 });
  }

  if (!verifyFlutterwaveWebhook(config, payload, signature)) {
    return NextResponse.json({ error: 'Invalid signature' }, { status: 400 });
  }

  const supabase = await createClient();

  await supabase.from('webhook_logs').insert({
    gateway_id: (await supabase.from('payment_gateways').select('id').eq('provider', 'flutterwave').eq('country_code', countryCode).single()).data?.id,
    event_type: body.event,
    payload: body,
    signature_valid: true,
  });

  if (body.event === 'charge.completed' && body.data?.status === 'successful') {
    const txRef = body.data.tx_ref;
    const verified = await verifyFlutterwavePayment(config, body.data.id);

    if (verified) {
      await supabase
        .from('transactions')
        .update({ payment_status: 'successful' })
        .eq('gateway_transaction_id', txRef);
    }
  }

  return NextResponse.json({ received: true });
}
'@

Save-File "src/app/api/webhooks/stripe/route.ts" @'
import { NextRequest, NextResponse } from 'next/server';
import { createClient } from '@/lib/supabase/server';
import { getStripeConfig, verifyStripeWebhook } from '@/lib/payments/stripe';

export async function POST(request: NextRequest) {
  const payload = await request.text();
  const signature = request.headers.get('stripe-signature');

  if (!signature) {
    return NextResponse.json({ error: 'Missing signature' }, { status: 400 });
  }

  const countryCode = 'US'; // Stripe typically US/EU

  const config = await getStripeConfig(countryCode);
  if (!config) {
    return NextResponse.json({ error: 'Gateway not configured' }, { status: 500 });
  }

  const event = await verifyStripeWebhook(config, payload, signature);
  if (!event) {
    return NextResponse.json({ error: 'Invalid signature' }, { status: 400 });
  }

  const supabase = await createClient();

  await supabase.from('webhook_logs').insert({
    gateway_id: (await supabase.from('payment_gateways').select('id').eq('provider', 'stripe').eq('country_code', countryCode).single()).data?.id,
    event_type: event.type,
    payload: event.data,
    signature_valid: true,
  });

  if (event.type === 'checkout.session.completed') {
    const sessionId = event.data.object.id;

    await supabase
      .from('transactions')
      .update({ payment_status: 'successful' })
      .eq('gateway_transaction_id', sessionId);
  }

  return NextResponse.json({ received: true });
}
'@

# --- Components: Ad Placement ---
Save-File "src/components/ads/AdSlot.tsx" @'
'use client';

import { useEffect } from 'react';
import { trackImpression, trackClick } from '@/lib/advertising';

interface AdSlotProps {
  ads: {
    campaignId: string;
    headline: string;
    description?: string;
    imageUrl?: string;
    ctaText?: string;
    destinationUrl: string;
  }[];
  placement: string;
  pageType: string;
}

export function AdSlot({ ads, placement, pageType }: AdSlotProps) {
  useEffect(() => {
    ads.forEach((ad) => {
      trackImpression(ad.campaignId, pageType, placement);
    });
  }, [ads, pageType, placement]);

  if (ads.length === 0) return null;

  return (
    <div className="ad-slot">
      {ads.map((ad) => (
        <a
          key={ad.campaignId}
          href={ad.destinationUrl}
          target="_blank"
          rel="noopener noreferrer sponsored"
          className="ad-item block p-4 border border-gray-200 rounded-lg bg-gray-50 hover:bg-gray-100 transition-colors"
          onClick={() => trackClick(ad.campaignId)}
        >
          <div className="flex items-center gap-4">
            {ad.imageUrl && (
              <img src={ad.imageUrl} alt={ad.headline} className="w-24 h-24 object-cover rounded" />
            )}
            <div className="flex-1">
              <p className="text-xs text-gray-500 mb-1">Sponsored</p>
              <h3 className="font-semibold text-navy-900">{ad.headline}</h3>
              {ad.description && <p className="text-sm text-navy-600 mt-1">{ad.description}</p>}
              {ad.ctaText && (
                <span className="inline-block mt-2 text-sm font-semibold text-brand-600">
                  {ad.ctaText} â†’
                </span>
              )}
            </div>
          </div>
        </a>
      ))}
    </div>
  );
}
'@

# --- Admin Page: Advertising Management ---
Save-File "src/app/(admin)/admin/advertising/page.tsx" @'
import { createClient } from '@/lib/supabase/server';
import Link from 'next/link';

export default async function AdminAdvertisingPage() {
  const supabase = await createClient();

  const { data: campaigns } = await supabase
    .from('ad_campaigns')
    .select('*, ad_targeting(*)')
    .order('created_at', { ascending: false });

  const { data: stats } = await supabase
    .from('ad_impressions')
    .select('campaign_id');

  const { data: clicks } = await supabase
    .from('ad_clicks')
    .select('campaign_id');

  const impressionsByCampaign = stats?.reduce((acc: any, curr: any) => {
    acc[curr.campaign_id] = (acc[curr.campaign_id] || 0) + 1;
    return acc;
  }, {}) || {};

  const clicksByCampaign = clicks?.reduce((acc: any, curr: any) => {
    acc[curr.campaign_id] = (acc[curr.campaign_id] || 0) + 1;
    return acc;
  }, {}) || {};

  return (
    <div className="p-6">
      <div className="flex justify-between items-center mb-6">
        <h1 className="text-2xl font-bold text-navy-900">Advertising Campaigns</h1>
        <Link
          href="/admin/advertising/new"
          className="px-4 py-2 bg-primary-600 text-white rounded-lg hover:bg-primary-700"
        >
          Create Campaign
        </Link>
      </div>

      <div className="space-y-4">
        {campaigns?.map((campaign) => (
          <div key={campaign.id} className="border border-line rounded-lg p-4">
            <div className="flex justify-between items-start">
              <div>
                <h3 className="font-semibold text-navy-900">{campaign.name}</h3>
                <p className="text-sm text-navy-600 mt-1">{campaign.headline}</p>
                <div className="flex gap-4 mt-2 text-xs text-navy-600">
                  <span>Status: <strong className="text-navy-900">{campaign.status}</strong></span>
                  <span>Budget: <strong className="text-navy-900">{campaign.budget || 'Unlimited'}</strong></span>
                  <span>
                    {new Date(campaign.start_date).toLocaleDateString()} - {new Date(campaign.end_date).toLocaleDateString()}
                  </span>
                </div>
              </div>
              <div className="text-right">
                <div className="text-sm text-navy-600">
                  <div>Impressions: <strong className="text-navy-900">{impressionsByCampaign[campaign.id] || 0}</strong></div>
                  <div>Clicks: <strong className="text-navy-900">{clicksByCampaign[campaign.id] || 0}</strong></div>
                </div>
              </div>
            </div>

            {campaign.ad_targeting.length > 0 && (
              <div className="mt-3 pt-3 border-t border-line">
                <p className="text-xs font-semibold text-navy-700 mb-1">Targeting:</p>
                <div className="flex flex-wrap gap-2">
                  {campaign.ad_targeting.map((target: any) => (
                    <span key={`${target.target_type}-${target.target_value}`} className="px-2 py-1 bg-soft rounded text-xs text-navy-700">
                      {target.target_type}: {target.target_value}
                    </span>
                  ))}
                </div>
              </div>
            )}

            <div className="mt-3 pt-3 border-t border-line flex gap-2">
              <Link
                href={`/admin/advertising/${campaign.id}`}
                className="px-3 py-1 text-sm bg-brand-600 text-white rounded hover:bg-brand-700"
              >
                Edit
              </Link>
              {campaign.status === 'draft' && (
                <button className="px-3 py-1 text-sm bg-green-600 text-white rounded hover:bg-green-700">
                  Activate
                </button>
              )}
              {campaign.status === 'active' && (
                <button className="px-3 py-1 text-sm bg-yellow-600 text-white rounded hover:bg-yellow-700">
                  Pause
                </button>
              )}
            </div>
          </div>
        ))}

        {(!campaigns || campaigns.length === 0) && (
          <div className="text-center py-12 text-navy-600">
            No campaigns yet. Create your first campaign to get started.
          </div>
        )}
      </div>
    </div>
  );
}
'@

# --- Admin Page: Payment Settings ---
Save-File "src/app/(admin)/admin/payment-settings/page.tsx" @'
import { createClient } from '@/lib/supabase/server';

export default async function PaymentSettingsPage() {
  const supabase = await createClient();

  const { data: gateways } = await supabase
    .from('payment_gateways')
    .select('*, payment_credentials(credential_type)')
    .order('country_code');

  const countries = ['NG', 'GH', 'GB', 'US'];
  const providers = ['paystack', 'flutterwave', 'stripe', 'paypal'];

  return (
    <div className="p-6">
      <h1 className="text-2xl font-bold text-navy-900 mb-6">Payment Gateway Settings</h1>

      <div className="space-y-6">
        {countries.map((country) => (
          <div key={country} className="border border-line rounded-lg p-4">
            <h2 className="text-lg font-semibold text-navy-900 mb-4">
              {country === 'NG' ? 'Nigeria' : country === 'GH' ? 'Ghana' : country === 'GB' ? 'United Kingdom' : 'United States'}
            </h2>

            <div className="space-y-3">
              {providers.map((provider) => {
                const gateway = gateways?.find((g) => g.country_code === country && g.provider === provider);
                const hasCredentials = gateway?.payment_credentials.length > 0;

                return (
                  <div key={provider} className="flex items-center justify-between p-3 bg-soft rounded">
                    <div>
                      <p className="font-medium text-navy-900 capitalize">{provider}</p>
                      <p className="text-xs text-navy-600">
                        {gateway?.is_enabled ? 'âœ“ Enabled' : 'âœ— Disabled'} |
                        Credentials: {hasCredentials ? 'âœ“ Configured' : 'âœ— Missing'}
                      </p>
                    </div>
                    <div className="flex gap-2">
                      <button className="px-3 py-1 text-sm bg-brand-600 text-white rounded hover:bg-brand-700">
                        Configure
                      </button>
                      <button className="px-3 py-1 text-sm border border-line rounded hover:bg-white">
                        {gateway?.is_enabled ? 'Disable' : 'Enable'}
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
'@

Write-Host "Phase 4 installer created successfully!"
Write-Host ""
Write-Host "Next steps:"
Write-Host "1. Run: powershell -NoProfile -ExecutionPolicy Bypass -File .\phase4-setup.ps1"
Write-Host "2. Run: npx supabase@latest db push --remote"
Write-Host "3. Set PAYMENT_CREDENTIALS_ENCRYPTION_KEY in .env.local (32-byte hex string)"
Write-Host "4. Run: npm run build"
Write-Host "5. Test payment flows with sandbox credentials"
Write-Host ""
Write-Host "Phase 4 implements:"
Write-Host "- Advertising campaigns with targeting"
Write-Host "- Payment gateway adapters (Paystack, Flutterwave, Stripe, PayPal)"
Write-Host "- Encrypted credential storage"
Write-Host "- Backend price calculation (never trust client)"
Write-Host "- Webhook verification"
Write-Host "- Competitor-ad protection for Featured/Growth/Scaling plans"
Write-Host "- Transaction history with price snapshots"
