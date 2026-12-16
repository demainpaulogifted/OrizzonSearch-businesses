"use client";
import { useState, useTransition } from "react";
import { Check, CreditCard, RefreshCw } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { useToast } from "@/components/toast";
import { purchasePlan, upgradePlan, renewSubscription, type PlanPurchaseResult } from "@/lib/subscriptions/actions";
import { initialActionState } from "@/lib/validation";

type Location = { id: string; name: string; city: string | null; country: string | null };
type Plan = { id: string; tier: string; name: string; currency_code: string; price_amount: number | string; duration_days: number; location_capacity: number; description: string | null };
type Subscription = { id: string; status: string; plan_snapshot: any; expires_at: string | null; subscription_locations?: { business_location_id: string }[] };

export function PlanSelector({ businessId, countryCode, locations, plans, existingSubs }: {
  businessId: string; countryCode: string; locations: Location[]; plans: Plan[]; existingSubs: Subscription[];
}) {
  const [selectedPlan, setSelectedPlan] = useState<string | null>(null);
  const [selectedLocs, setSelectedLocs] = useState<Set<string>>(new Set());
  const [pending, start] = useTransition();
  const { push } = useToast();
  const plan = plans.find(p => p.id === selectedPlan);
  function toggleLoc(id: string) {
    const next = new Set(selectedLocs);
    if (next.has(id)) next.delete(id);
    else if (plan && next.size >= plan.location_capacity) { push(`This plan covers up to ${plan.location_capacity} locations.`, "error"); return; }
    else next.add(id);
    setSelectedLocs(next);
  }
  async function checkout() {
    if (!plan) return push("Select a plan first.", "error");
    if (!selectedLocs.size) return push("Select at least one location.", "error");
    const fd = new FormData(); fd.set("planId", plan.id); fd.set("businessId", businessId);
    selectedLocs.forEach(id => fd.append("locationIds", id));
    start(async () => {
      const selected = [...selectedLocs].sort();
      const selectedSet = new Set(selected);

      const activeMatch = existingSubs.find(s =>
        ["active", "trial", "past_due"].includes(s.status) &&
        (s.subscription_locations ?? []).length > 0 &&
        (s.subscription_locations ?? []).every(x => selectedSet.has(x.business_location_id))
      );

      let result: PlanPurchaseResult;
      if (activeMatch) {
        const upgradeData = new FormData();
        upgradeData.set("previousSubscriptionId", activeMatch.id);
        upgradeData.set("newPlanId", plan.id);
        selected.forEach(id => upgradeData.append("locationIds", id));
        result = await upgradePlan(initialActionState, upgradeData);
      } else {
        result = await purchasePlan(initialActionState, fd);
      }

      if (result.ok && result.paymentUrl) {
        window.location.assign(result.paymentUrl);
        return;
      }
      push(result.error || "Could not start checkout.", "error");
    });
  }
  function renew(id: string) {
    start(async () => {
      const result = await renewSubscription(id);
      if (result.ok && result.paymentUrl) { window.location.assign(result.paymentUrl); return; }
      push(result.error || "Could not start renewal.", "error");
    });
  }
  return <div className="space-y-4">
    {existingSubs.filter(s => ["active","trial","past_due","expired"].includes(s.status)).map(s => <Card key={s.id} className="flex flex-wrap items-center justify-between gap-3 p-4">
      <div><p className="text-sm font-bold text-navy-900">{s.plan_snapshot?.name ?? "Current plan"} Ã‚Â· {s.status}</p><p className="text-xs text-navy-600">{s.expires_at ? `Expires ${new Date(s.expires_at).toLocaleDateString()}` : "No fixed expiry"}</p></div>
      <button type="button" onClick={() => renew(s.id)} disabled={pending} className="inline-flex items-center gap-2 rounded-lg border border-line px-3 py-2 text-xs font-semibold text-navy-900 disabled:opacity-50"><RefreshCw className="size-4" /> Renew</button>
    </Card>)}
    {plans.length === 0 ? <Card className="p-5 text-sm text-navy-600">No active plans are configured for {countryCode}. Contact the administrator.</Card> : <Card className="p-5">
      <h2 className="mb-1 text-sm font-extrabold text-navy-900">Choose a plan Ã‚Â· {countryCode}</h2>
      <p className="mb-3 text-xs text-navy-600">Prices and limits below come from the administrator's current country pricing.</p>
      <div className="grid gap-3 md:grid-cols-3 lg:grid-cols-5">{plans.map(p => <button key={p.id} type="button" onClick={() => { setSelectedPlan(p.id); setSelectedLocs(new Set()); }} className={`rounded-xl border p-4 text-left ${selectedPlan === p.id ? "border-primary-600 bg-primary-50 ring-2 ring-primary-200" : "border-line bg-white hover:border-brand-600"}`}>
        <p className="text-sm font-extrabold text-navy-900">{p.name}</p>
        <p className="mt-1 text-lg font-extrabold text-primary-700">{p.currency_code} {Number(p.price_amount).toLocaleString()}</p>
        <p className="mt-1 text-[11px] text-navy-600">{p.duration_days > 0 ? `${p.duration_days} days` : "No fixed expiry"} Ã‚Â· up to {p.location_capacity} location(s)</p>
        {p.description && <p className="mt-2 text-xs text-navy-600">{p.description}</p>}
      </button>)}</div>
    </Card>}
    {plan && <Card className="p-5"><h2 className="mb-1 text-sm font-extrabold text-navy-900">Choose locations for {plan.name}</h2>
      <p className="mb-3 text-xs text-navy-600">You can select up to {plan.location_capacity} locations in {countryCode}. Existing active plans remain active until payment for this plan is verified.</p>
      <div className="space-y-2">{locations.map(l => <label key={l.id} className={`flex cursor-pointer items-center justify-between gap-3 rounded-lg border p-3 ${selectedLocs.has(l.id) ? "border-primary-600 bg-primary-50" : "border-line bg-white"}`}>
        <div className="flex items-center gap-3"><input type="checkbox" checked={selectedLocs.has(l.id)} onChange={() => toggleLoc(l.id)} /><div><p className="text-sm font-bold text-navy-900">{l.name}</p><p className="text-xs text-navy-600">{[l.city,l.country].filter(Boolean).join(", ")}</p></div></div>{selectedLocs.has(l.id) && <Check className="size-5 text-primary-700" />}
      </label>)}</div>
      <div className="mt-4 flex items-center justify-between"><p className="text-xs text-navy-600">{selectedLocs.size} / {plan.location_capacity} selected</p>
        <Button onClick={checkout} disabled={pending || selectedLocs.size === 0}><CreditCard className="size-4" /> {pending ? "Starting checkout..." : `Pay ${plan.currency_code} ${Number(plan.price_amount).toLocaleString()} with Flutterwave`}</Button></div>
    </Card>}
  </div>;
}
