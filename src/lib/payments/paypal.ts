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