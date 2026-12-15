import { NextRequest, NextResponse } from 'next/server';
import { createAdminClient } from '@/lib/supabase/admin';
import { getFlutterwaveConfig, verifyFlutterwavePayment } from '@/lib/payments/flutterwave';

export async function GET(request: NextRequest) {
  const url = new URL(request.url);
  const txRef = url.searchParams.get('tx_ref');
  const transactionId = url.searchParams.get('transaction_id');
  const status = url.searchParams.get('status');
  const destination = new URL('/dashboard/businesses?payment=processing', request.url);

  if (status !== 'successful' || !txRef || !transactionId) {
    destination.searchParams.set('payment', 'not-completed');
    return NextResponse.redirect(destination);
  }

  const supabase = createAdminClient();
  const { data: transaction } = await supabase
    .from('transactions')
    .select('id, gateway_id, gateway_transaction_id, amount, currency, payment_status, transaction_type, business_id')
    .eq('gateway_transaction_id', txRef)
    .maybeSingle();

  if (!transaction || transaction.payment_status === 'failed' || transaction.payment_status === 'refunded') {
    destination.searchParams.set('payment', 'not-verified');
    return NextResponse.redirect(destination);
  }

  if (transaction.payment_status !== 'successful') {
    const { data: gateway } = await supabase
      .from('payment_gateways')
      .select('country_code')
      .eq('id', transaction.gateway_id)
      .single();
    const config = gateway ? await getFlutterwaveConfig(gateway.country_code) : null;
    const verified = config && await verifyFlutterwavePayment(config, transactionId, {
      txRef,
      amount: Number(transaction.amount),
      currency: transaction.currency,
    });

    if (!verified) {
      destination.searchParams.set('payment', 'not-verified');
      return NextResponse.redirect(destination);
    }

    const { error } = await supabase
      .from('transactions')
      .update({ payment_status: 'successful' })
      .eq('id', transaction.id)
      .eq('payment_status', 'pending');
    if (error) {
      destination.searchParams.set('payment', 'verification-error');
      return NextResponse.redirect(destination);
    }
  }

  if (transaction.transaction_type === 'listing_fee' && transaction.business_id) {
    await supabase.from('businesses')
      .update({ submission_status: 'submitted', submitted_at: new Date().toISOString() })
      .eq('id', transaction.business_id)
      .eq('submission_status', 'payment_pending');
  }

  destination.searchParams.set('payment', 'received');
  return NextResponse.redirect(destination);
}