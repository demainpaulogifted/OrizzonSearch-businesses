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