import { NextResponse } from 'next/server';

export async function POST() {
  return NextResponse.json(
    { error: 'Paystack payments are not supported on this platform' },
    { status: 410 }
  );
}
