"use client";
import { useState, useTransition, useEffect } from "react";
import { Check, Zap } from "lucide-react";
import { Button, Card } from "@/components/ui";
import { useToast } from "@/components/toast";
import { purchasePlan } from "@/lib/subscriptions/actions";
import { initialActionState } from "@/lib/validation";

type Location = { id: string; name: string; city: string | null; country: string | null };
type Plan = { id: string; tier: string; name: string; price_amount: any; duration_days: number; location_capacity: number; description: string | null };

export function PlanSelector({ businessId, locations, plans }: {
  businessId: string; locations: Location[]; plans: Plan[]; existingSubs: any[];
}) {
  const [selectedPlan, setSelectedPlan] = useState<string | null>(null);
  const [selectedLocs, setSelectedLocs] = useState<Set<string>>(new Set());
  const [state, setState] = useState(initialActionState);
  const [pending, start] = useTransition();
  const { push } = useToast();

  const plan = plans.find((p) => p.id === selectedPlan);
  const canSelect = (locId: string) => !plan || selectedLocs.size < plan.location_capacity || selectedLocs.has(locId);

  function toggleLoc(locId: string) {
    const next = new Set(selectedLocs);
    if (next.has(locId)) next.delete(locId);
    else if (plan && next.size >= plan.location_capacity) {
      push(`This plan covers up to ${plan.location_capacity} location(s)`, "error"); return;
    } else next.add(locId);
    setSelectedLocs(next);
  }

  async function submit() {
    if (!selectedPlan) return push("Select a plan first", "error");
    if (selectedLocs.size === 0) return push("Select at least one location", "error");
    start(async () => {
      const fd = new FormData();
      fd.set("planId", selectedPlan);
      selectedLocs.forEach((id) => fd.append("locationIds", id));
      const r = await purchasePlan(initialActionState, fd);
      setState(r);
      if (r.ok) push(r.message ?? "Plan selected", "success");
      else push(r.error ?? "Failed", "error");
    });
  }

  if (plans.length === 0) {
    return <Card className="p-5 text-sm text-navy-600">No plans available for your region yet.</Card>;
  }

  return (
    <div className="space-y-4">
      <Card className="p-5">
        <h2 className="mb-3 text-sm font-extrabold text-navy-900">Choose a plan</h2>
        <div className="grid gap-3 md:grid-cols-3 lg:grid-cols-5">
          {plans.map((p) => (
            <button
              key={p.id}
              onClick={() => { setSelectedPlan(p.id); setSelectedLocs(new Set()); }}
              className={`rounded-xl border p-4 text-left transition-all ${selectedPlan === p.id ? "border-primary-600 bg-primary-50 ring-2 ring-primary-200" : "border-line bg-white hover:border-brand-600"}`}
            >
              <p className="text-sm font-extrabold text-navy-900">{p.name}</p>
              <p className="mt-1 text-lg font-extrabold text-primary-700">
                â‚¦{Number(p.price_amount).toLocaleString()}
                <span className="text-xs font-normal text-navy-600">{p.duration_days > 0 ? " / year" : ""}</span>
              </p>
              <p className="mt-1 text-[11px] text-navy-600">{p.location_capacity} location{p.location_capacity === 1 ? "" : "s"}</p>
            </button>
          ))}
        </div>
      </Card>

      {plan && (
        <Card className="p-5">
          <h2 className="mb-1 text-sm font-extrabold text-navy-900">Select locations</h2>
          <p className="mb-3 text-xs text-navy-600">
            {plan.tier === "verified"
              ? "Choose up to 3 business locations to include in your Verified plan. These stay locked for the subscription term."
              : `Select up to ${plan.location_capacity} location(s) for ${plan.name}.`}
          </p>
          <div className="space-y-2">
            {locations.map((l) => (
              <label key={l.id}
                className={`flex cursor-pointer items-center justify-between gap-3 rounded-lg border p-3 ${selectedLocs.has(l.id) ? "border-primary-600 bg-primary-50" : "border-line bg-white"} ${canSelect(l.id) ? "" : "opacity-50"}`}>
                <div className="flex items-center gap-3">
                  <input type="checkbox" checked={selectedLocs.has(l.id)} onChange={() => toggleLoc(l.id)} disabled={!canSelect(l.id)} />
                  <div>
                    <p className="text-sm font-bold text-navy-900">{l.name}</p>
                    <p className="text-xs text-navy-600">{[l.city, l.country].filter(Boolean).join(", ")}</p>
                  </div>
                </div>
                {selectedLocs.has(l.id) && <Check className="size-5 text-primary-700" />}
              </label>
            ))}
          </div>
          <div className="mt-4 flex items-center justify-between">
            <p className="text-xs text-navy-600">{selectedLocs.size} / {plan.location_capacity} selected</p>
            <Button onClick={submit} disabled={pending || selectedLocs.size === 0}>
              {pending ? "Processingâ€¦" : <><Zap className="size-4" /> Select {plan.name}</>}
            </Button>
          </div>
        </Card>
      )}
    </div>
  );
}