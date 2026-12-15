'use client';
import { approveEvent, rejectEvent } from '@/lib/admin/actions';
import { Check, X } from 'lucide-react';
import { useState } from 'react';

export function ApproveEventButton({ eventId }: { eventId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button onClick={async () => { setLoading(true); await approveEvent(eventId); setLoading(false); }}
      disabled={loading}
      className="px-3 py-1 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 disabled:opacity-50">
      <Check className="size-4 inline" />
    </button>
  );
}

export function RejectEventButton({ eventId }: { eventId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button onClick={async () => {
      const reason = prompt('Rejection reason:');
      if (!reason) return;
      setLoading(true); await rejectEvent(eventId, reason); setLoading(false);
    }} disabled={loading}
      className="px-3 py-1 bg-red-600 text-white rounded-lg text-sm font-semibold hover:bg-red-700 disabled:opacity-50">
      <X className="size-4 inline" />
    </button>
  );
}