'use client';

import { approveBusiness, rejectBusiness, suspendBusiness } from '@/lib/admin/actions';
import { Check, X, AlertCircle } from 'lucide-react';
import { useState } from 'react';

export function ApproveButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);

  return (
    <button
      onClick={async () => {
        if (!window.confirm('Approve and publish this paid business listing?')) return;
        setLoading(true);
        try {
          const result = await approveBusiness(businessId);
          if (!result.success) window.alert(result.error || 'Approval failed.');
          else window.location.reload();
        } catch {
          window.alert('Approval failed. Please try again.');
        } finally {
          setLoading(false);
        }
      }}
      disabled={loading}
      className="rounded-lg bg-green-600 px-3 py-2 text-sm font-semibold text-white hover:bg-green-700 disabled:opacity-50"
    >
      <Check className="inline size-4" /> {loading ? 'Approving…' : 'Approve'}
    </button>
  );
}

export function RejectButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);

  return (
    <button
      onClick={async () => {
        const reason = window.prompt('Enter the reason this business is being rejected:');
        if (!reason || reason.trim().length < 5) {
          if (reason !== null) window.alert('Please provide at least 5 characters.');
          return;
        }
        setLoading(true);
        try {
          const result = await rejectBusiness(businessId, reason);
          if (!result.success) window.alert(result.error || 'Rejection failed.');
          else window.location.reload();
        } catch {
          window.alert('Rejection failed. Please try again.');
        } finally {
          setLoading(false);
        }
      }}
      disabled={loading}
      className="rounded-lg bg-red-600 px-3 py-2 text-sm font-semibold text-white hover:bg-red-700 disabled:opacity-50"
    >
      <X className="inline size-4" /> {loading ? 'Rejecting…' : 'Reject'}
    </button>
  );
}

export function SuspendButton({ businessId }: { businessId: string }) {
  const [loading, setLoading] = useState(false);

  return (
    <button
      onClick={async () => {
        const reason = window.prompt('Enter the reason for suspending this business:');
        if (!reason || !reason.trim()) return;
        setLoading(true);
        try {
          const result = await suspendBusiness(businessId, reason);
          if (!result.success) window.alert(result.error || 'Suspension failed.');
          else window.location.reload();
        } catch {
          window.alert('Suspension failed. Please try again.');
        } finally {
          setLoading(false);
        }
      }}
      disabled={loading}
      className="rounded-lg bg-amber-600 px-3 py-2 text-sm font-semibold text-white hover:bg-amber-700 disabled:opacity-50"
    >
      <AlertCircle className="inline size-4" /> {loading ? 'Suspending…' : 'Suspend'}
    </button>
  );
}