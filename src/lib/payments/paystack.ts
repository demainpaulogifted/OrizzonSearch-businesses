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