"use client";
import { useState } from "react";
import { approveEvent, rejectEvent } from "@/lib/events/admin-actions";
import { Check, X } from "lucide-react";

export function ApproveEventButton({ eventId }: { eventId: string }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  return <div><button type="button" disabled={busy} onClick={async () => { setBusy(true); setError(""); const r = await approveEvent(eventId); setBusy(false); if (!r.success) setError(r.error || "Approval failed"); }} className="rounded-lg bg-green-600 px-3 py-2 text-sm font-semibold text-white disabled:opacity-50"><Check className="inline size-4" /> Approve</button>{error && <p className="mt-1 text-xs text-red-600">{error}</p>}</div>;
}
export function RejectEventButton({ eventId }: { eventId: string }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  return <div><button type="button" disabled={busy} onClick={async () => { const reason = window.prompt("Enter the reason for rejecting this event:"); if (!reason) return; setBusy(true); setError(""); const r = await rejectEvent(eventId, reason); setBusy(false); if (!r.success) setError(r.error || "Rejection failed"); }} className="rounded-lg bg-red-600 px-3 py-2 text-sm font-semibold text-white disabled:opacity-50"><X className="inline size-4" /> Reject</button>{error && <p className="mt-1 text-xs text-red-600">{error}</p>}</div>;
}