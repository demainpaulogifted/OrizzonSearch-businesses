"use client";
import { useState } from "react";
import { CreditCard } from "lucide-react";
import { retryListingPayment } from "@/lib/business/actions";
import { buttonClasses } from "@/components/ui";
export function CompletePaymentButton({ businessId }: { businessId: string }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  async function start() {
    if (busy) return;
    setBusy(true); setError(null);
    try {
      const r = await retryListingPayment(businessId);
      if (r.ok && r.paymentUrl) { window.location.assign(r.paymentUrl); return; }
      setError(r.error || "Could not start checkout.");
    } catch { setError("Could not start checkout. Please try again."); }
    finally { setBusy(false); }
  }
  return (
    <div className="flex flex-col gap-1">
      <button type="button" onClick={start} disabled={busy} className={buttonClasses("primary", "sm")}>
        <CreditCard className="size-4" /> {busy ? "Starting checkout..." : "Complete payment"}
      </button>
      {error && <p className="text-xs text-red-600">{error}</p>}
    </div>
  );
}