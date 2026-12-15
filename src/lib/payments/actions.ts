'use server';

import { createClient } from '@/lib/supabase/server';
import { calculatePrice } from '@/lib/pricing';
import { getFlutterwaveConfig, initializeFlutterwavePayment } from './flutterwave';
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
  if (!user.email) return { success: false, error: 'Your account needs an email address to make a payment' };

  if (gateway !== 'flutterwave') {
    return { success: false, error: 'Only Flutterwave payments are currently supported' };
  }

  let pricing;
  try {
    pricing = await calculatePrice(priceableType, priceableId, country, currency, discountCode);
  } catch (err: any) {
    return { success: false, error: err?.message || 'Unable to calculate payment amount' };
  }

  const config = await getFlutterwaveConfig(country);
  if (!config) {
    return { success: false, error: 'Flutterwave is not configured for this country' };
  }

  const txRef = `ORZ_${randomUUID()}`;

  let paymentUrl: string;
  try {
    const result = await initializeFlutterwavePayment(
      config,
      pricing.finalPrice,
      pricing.currency,
      user.email,
      txRef
    );
    paymentUrl = result.link;
  } catch {
    return { success: false, error: 'Unable to initialize Flutterwave payment' };
  }

  const { data: gatewayData, error: gatewayError } = await supabase
    .from('payment_gateways')
    .select('id')
    .eq('provider', 'flutterwave')
    .eq('country_code', country)
    .single();

  if (gatewayError || !gatewayData) {
    return { success: false, error: 'Flutterwave payment configuration was not found' };
  }

  const { error: transactionError } = await supabase.from('transactions').insert({
    user_id: user.id,
    transaction_type: transactionType,
    related_id: priceableId,
    gateway_id: gatewayData.id,
    gateway_transaction_id: txRef,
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

  if (transactionError) {
    return { success: false, error: 'Could not save the pending transaction. Please contact support before retrying.' };
  }

  return { success: true, paymentUrl };
}
