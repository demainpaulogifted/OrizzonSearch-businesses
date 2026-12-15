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