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