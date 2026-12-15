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