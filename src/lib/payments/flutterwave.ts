import { createAdminClient } from '@/lib/supabase/admin';
import { decrypt } from '@/lib/encryption';

export interface FlutterwaveConfig {
  publicKey: string;
  secretKey: string;
  webhookSecret: string;
}

export async function getFlutterwaveConfig(countryCode: string): Promise<FlutterwaveConfig | null> {
  const envPublicKey = process.env.FLUTTERWAVE_PUBLIC_KEY;
  const envSecretKey = process.env.FLUTTERWAVE_SECRET_KEY;
  const envWebhookSecret = process.env.FLUTTERWAVE_WEBHOOK_SECRET;

  if (envPublicKey && envSecretKey && envWebhookSecret) {
    return {
      publicKey: envPublicKey,
      secretKey: envSecretKey,
      webhookSecret: envWebhookSecret,
    };
  }

  const supabase = createAdminClient();
  const { data: gateway, error: gatewayError } = await supabase
    .from('payment_gateways')
    .select('id')
    .eq('provider', 'flutterwave')
    .eq('country_code', countryCode)
    .eq('is_enabled', true)
    .maybeSingle();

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
  const siteUrl = (process.env.NEXT_PUBLIC_SITE_URL || process.env.NEXT_PUBLIC_APP_URL || process.env.VERCEL_URL ? `https://${process.env.VERCEL_URL}` : '').replace(/\/$/, '');
  if (!siteUrl) {
    throw new Error('NEXT_PUBLIC_SITE_URL is not configured. Set it to your live Vercel URL (e.g. https://orizzon-search-business-psi.vercel.app)');
  }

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
      redirect_url: `${siteUrl}/payments/callback`,
      customer: { email },
      customizations: {
        title: 'OrizzonSearch Listing Fee',
        description: 'One-time fee to list your business on OrizzonSearch',
      },
      meta: {
        purpose: 'listing_fee',
      },
    }),
  });

  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    const msg = data?.message || data?.data?.message || response.statusText || 'Unknown error';
    throw new Error(`Flutterwave initialization failed (${response.status}): ${msg}`);
  }
  if (!data?.data?.link) {
    throw new Error(`Flutterwave did not return a checkout link. Response: ${JSON.stringify(data)}`);
  }
  return data.data;
}

export async function verifyFlutterwavePayment(
  config: FlutterwaveConfig,
  transactionId: string,
  expected?: { txRef: string; amount: number; currency: string }
): Promise<boolean> {
  if (!/^\d+$/.test(transactionId)) return false;
  const response = await fetch(`https://api.flutterwave.com/v3/transactions/${transactionId}/verify`, {
    headers: { Authorization: `Bearer ${config.secretKey}` },
    cache: 'no-store',
  });
  if (!response.ok) return false;
  const result = await response.json();
  const payment = result?.data;
  if (result?.status !== 'success' || payment?.status !== 'successful') return false;
  if (expected) {
    if (payment.tx_ref !== expected.txRef) return false;
    if (Number(payment.amount) < expected.amount) return false;
    if (String(payment.currency).toUpperCase() !== expected.currency.toUpperCase()) return false;
  }
  return true;
}

export function verifyFlutterwaveWebhook(config: FlutterwaveConfig, payload: string, signature: string): boolean {
  void payload;
  if (!config.webhookSecret || !signature) return false;
  const crypto = require('node:crypto');
  const expected = Buffer.from(config.webhookSecret, 'utf8');
  const received = Buffer.from(signature, 'utf8');
  return expected.length === received.length && crypto.timingSafeEqual(expected, received);
}

