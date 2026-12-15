"use client";

import { useState, useTransition } from "react";
import { saveListingFeePrice } from "@/lib/admin/actions";

export function FeeForm({ countryCode, countryName, currencies, currentFee }: {
  countryCode: string;
  countryName: string;
  currencies: string[];
  currentFee?: { currency_code: string; amount: number; is_active: boolean } | null;
}) {
  const [message, setMessage] = useState("");
  const [pending, startTransition] = useTransition();

  function submit(formData: FormData) {
    setMessage("");
    startTransition(async () => {
      const result = await saveListingFeePrice(formData);
      setMessage(result.success ? "Fee saved successfully." : result.error || "Could not save fee.");
    });
  }

  return (
    <form action={submit} className="grid gap-4 rounded-xl border border-line bg-white p-4 md:grid-cols-[1.4fr_1fr_1fr_auto] md:items-end">
      <input type="hidden" name="country_code" value={countryCode} />
      <div><p className="font-semibold text-navy-900">{countryName}</p><p className="text-xs text-navy-500">{countryCode}</p></div>
      <label className="block space-y-1"><span className="text-sm font-medium">Currency</span>
        <select name="currency_code" required disabled={!currencies.length} defaultValue={currentFee?.currency_code || currencies[0]} className="w-full rounded-lg border border-line bg-white px-3 py-2">
          {currencies.map(code => <option key={code} value={code}>{code}</option>)}
        </select>
      </label>
      <label className="block space-y-1"><span className="text-sm font-medium">Listing fee</span>
        <input name="amount" type="number" min="0.01" step="0.01" required defaultValue={currentFee?.amount ?? ""} placeholder="Enter amount" className="w-full rounded-lg border border-line px-3 py-2" />
      </label>
      <div className="flex flex-col gap-2">
        <label className="flex items-center gap-2 text-sm"><input type="checkbox" name="is_active" defaultChecked={currentFee?.is_active ?? true} /> Active</label>
        <button type="submit" disabled={pending || !currencies.length} className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-semibold text-white hover:bg-brand-700 disabled:opacity-40">
          {pending ? "Saving..." : "Save fee"}
        </button>
      </div>
      {message && <p aria-live="polite" className="text-sm text-navy-700 md:col-span-4">{message}</p>}
      {currentFee && <p className="text-xs text-navy-500 md:col-span-4">Previously saved: {currentFee.currency_code} {Number(currentFee.amount).toLocaleString()}</p>}
    </form>
  );
}