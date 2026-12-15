'use client';
import { approveBusiness, rejectBusiness, suspendBusiness } from '@/lib/admin/actions';
import { Check, X, AlertCircle } from 'lucide-react';
import { useState } from 'react';

export function ApproveButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button onClick={async () => { setLoading(true); await approveBusiness(businessId); setLoading(false); }}
      disabled={loading}
      className="px-3 py-1 bg-green-600 text-white rounded-lg text-sm font-semibold hover:bg-green-700 disabled:opacity-50">
      <Check className="size-4 inline" />
    </button>
  );
}

export function RejectButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button onClick={async () => {
      const reason = prompt('Rejection reason:');
      if (!reason) return;
      setLoading(true); await rejectBusiness(businessId, reason); setLoading(false);
    }} disabled={loading}
      className="px-3 py-1 bg-red-600 text-white rounded-lg text-sm font-semibold hover:bg-red-700 disabled:opacity-50">
      <X className="size-4 inline" />
    </button>
  );
}

export function SuspendButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);
  return (
    <button onClick={async () => {
      const reason = prompt('Suspension reason:');
      if (!reason) return;
      setLoading(true); await suspendBusiness(businessId, reason); setLoading(false);
    }} disabled={loading}
      className="px-3 py-1 bg-amber-600 text-white rounded-lg text-sm font-semibold hover:bg-amber-700 disabled:opacity-50">
      <AlertCircle className="size-4 inline" />
    </button>
  );
}