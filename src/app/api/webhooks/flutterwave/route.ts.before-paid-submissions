import { NextRequest, NextResponse } from 'next/server';
import { createAdminClient } from '@/lib/supabase/admin';
import {
  getFlutterwaveConfig,
  verifyFlutterwaveWebhook,
  verifyFlutterwavePayment,
} from '@/lib/payments/flutterwave';

export async function POST(request: NextRequest) {
  const payload = await request.text();
  let body: any;

  try {
    body = JSON.parse(payload);
  } catch {
    return NextResponse.json({ error: 'Invalid JSON' }, { status: 400 });
  }

  const txRef = body?.data?.tx_ref;
  const transactionId = body?.data?.id;
  const signature = request.headers.get('verif-hash');

  if (!signature || !txRef || !transactionId) {
    return NextResponse.json({ error: 'Invalid webhook data' }, { status: 400 });
  }

  const supabase = createAdminClient();

  const { data: transaction, error: transactionError } = await supabase
    .from('transactions')
    .select('id, gateway_id, gateway_transaction_id, amount, currency, payment_status')
    .eq('gateway_transaction_id', txRef)
    .maybeSingle();

  if (transactionError || !transaction) {
    return NextResponse.json({ error: 'Transaction not found' }, { status: 404 });
  }

  if (transaction.payment_status === 'successful') {
    return NextResponse.json({ received: true });
  }

  if (transaction.payment_status !== 'pending') {
    return NextResponse.json({ error: 'Transaction is not pending' }, { status: 409 });
  }

  const { data: gateway, error: gatewayError } = await supabase
    .from('payment_gateways')
    .select('country_code')
    .eq('id', transaction.gateway_id)
    .single();

  if (gatewayError || !gateway) {
    return NextResponse.json({ error: 'Payment gateway not found' }, { status: 500 });
  }

  const config = await getFlutterwaveConfig(gateway.country_code);

  if (!config || !verifyFlutterwaveWebhook(config, payload, signature)) {
    return NextResponse.json({ error: 'Invalid signature' }, { status: 400 });
  }

  if (body.event !== 'charge.completed' || body.data.status !== 'successful') {
    return NextResponse.json({ received: true });
  }

  const verified = await verifyFlutterwavePayment(config, String(transactionId), {
    txRef,
    amount: Number(transaction.amount),
    currency: transaction.currency,
  });

  if (!verified) {
    return NextResponse.json({ error: 'Payment verification failed' }, { status: 400 });
  }

  const { error: updateError } = await supabase
    .from('transactions')
    .update({ payment_status: 'successful' })
    .eq('id', transaction.id)
    .eq('payment_status', 'pending');

  if (updateError) {
    return NextResponse.json({ error: 'Could not update transaction' }, { status: 500 });
  }

  return NextResponse.json({ received: true });
}
