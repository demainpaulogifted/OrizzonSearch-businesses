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