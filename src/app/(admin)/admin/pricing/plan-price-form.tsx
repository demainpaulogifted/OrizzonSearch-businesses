"use client";
import { useState, useTransition } from "react";
import { saveBusinessPlanPrice } from "@/lib/admin/plan-actions";

type Country = { code: string; name: string };
type Plan = {
  id?: string; tier: string; country_code: string; currency_code: string; name: string;
  description: string | null; price_amount: number | string; duration_days: number;
  location_capacity: number; is_active: boolean;
};
type CurrencyOption = { country_code: string; currency_code: string };

export function PlanPriceForm({ plan, countries, currencyOptions }: {
  plan?: Plan | null; countries: Country[]; currencyOptions: CurrencyOption[];
}) {
  const [pending, startTransition] = useTransition();
  const [message, setMessage] = useState("");
  const [countryCode, setCountryCode] = useState(plan?.country_code ?? countries[0]?.code ?? "NG");
  const [currencyCode, setCurrencyCode] = useState(plan?.currency_code ?? currencyOptions.find(x => x.country_code === (countries[0]?.code ?? "NG"))?.currency_code ?? "");
  const current: Plan = plan ?? {
    tier: "basic", country_code: countries[0]?.code ?? "NG", currency_code: currencyOptions.find(x => x.country_code === (countries[0]?.code ?? "NG"))?.currency_code ?? "",
    name: "", description: "", price_amount: "", duration_days: 365, location_capacity: 1, is_active: true,
  };
  const availableCurrencies = currencyOptions.filter(x => x.country_code === countryCode).map(x => x.currency_code);
  const effectiveCurrency = availableCurrencies.includes(currencyCode) ? currencyCode : availableCurrencies[0] ?? "";
  function submit(formData: FormData) {
    setMessage("");
    startTransition(async () => {
      const result = await saveBusinessPlanPrice(formData);
      setMessage(result.success ? "Plan price saved." : result.error || "Unable to save plan.");
    });
  }
  return (
    <form action={submit} className="grid gap-3 rounded-xl border border-line bg-white p-4 md:grid-cols-4 md:items-end">
      {current.id && <input type="hidden" name="plan_id" value={current.id} />}
      <label className="space-y-1 text-sm"><span className="block font-medium">Plan tier</span>
        <select name="tier" defaultValue={current.tier} className="w-full rounded-lg border border-line bg-white px-3 py-2">
          {["basic","verified","featured","growth","scaling"].map(v => <option key={v} value={v}>{v[0].toUpperCase()+v.slice(1)}</option>)}
        </select>
      </label>
      <label className="space-y-1 text-sm"><span className="block font-medium">Country</span>
        <select name="country_code" value={countryCode} onChange={e => setCountryCode(e.target.value)} className="w-full rounded-lg border border-line bg-white px-3 py-2">
          {countries.map(c => <option key={c.code} value={c.code}>{c.name} ({c.code})</option>)}
        </select>
      </label>
      <label className="space-y-1 text-sm"><span className="block font-medium">Flutterwave currency</span>
        <select name="currency_code" value={effectiveCurrency} onChange={e => setCurrencyCode(e.target.value)} required disabled={!availableCurrencies.length} className="w-full rounded-lg border border-line bg-white px-3 py-2">
          {availableCurrencies.map(c => <option key={c} value={c}>{c}</option>)}
        </select>
      </label>
      <label className="space-y-1 text-sm"><span className="block font-medium">Plan name</span>
        <input name="name" required maxLength={100} defaultValue={current.name} className="w-full rounded-lg border border-line px-3 py-2" />
      </label>
      <label className="space-y-1 text-sm"><span className="block font-medium">Amount</span>
        <input name="price_amount" type="number" min="0.01" step="0.01" required defaultValue={current.price_amount} className="w-full rounded-lg border border-line px-3 py-2" />
      </label>
      <label className="space-y-1 text-sm"><span className="block font-medium">Duration (days; 0 = unlimited)</span>
        <input name="duration_days" type="number" min="0" max="3650" step="1" required defaultValue={current.duration_days} className="w-full rounded-lg border border-line px-3 py-2" />
      </label>
      <label className="space-y-1 text-sm"><span className="block font-medium">Location capacity</span>
        <input name="location_capacity" type="number" min="1" max="500" step="1" required defaultValue={current.location_capacity} className="w-full rounded-lg border border-line px-3 py-2" />
      </label>
      <label className="flex items-center gap-2 pb-2 text-sm"><input type="checkbox" name="is_active" defaultChecked={current.is_active} /> Active for merchants</label>
      <label className="space-y-1 text-sm md:col-span-3"><span className="block font-medium">Description</span>
        <input name="description" maxLength={500} defaultValue={current.description ?? ""} className="w-full rounded-lg border border-line px-3 py-2" />
      </label>
      <button disabled={pending} className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-semibold text-white disabled:opacity-50">
        {pending ? "Saving..." : current.id ? "Save plan" : "Add plan"}
      </button>
      {message && <p role="status" className="text-sm text-navy-700 md:col-span-4">{message}</p>}
    </form>
  );
}