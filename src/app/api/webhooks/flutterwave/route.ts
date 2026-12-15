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