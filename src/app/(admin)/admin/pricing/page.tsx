import type { Metadata } from "next";
import { createClient } from "@/lib/supabase/server";
import { FeeForm } from "./fee-form";

export const metadata: Metadata = { title: "Price Settings" };

export default async function PricingPage() {
  const supabase = await createClient();
  const db = supabase as any;
  const [{ data: countries, error: countryError }, { data: allowed, error: allowedError }, { data: fees }] = await Promise.all([
    db.from("countries").select("code,name,currency_code").eq("is_active", true).order("name"),
    db.from("flutterwave_country_currencies").select("country_code,currency_code").order("currency_code"),
    db.from("listing_fee_prices").select("country_code,currency_code,amount,is_active"),
  ]);

  if (countryError || allowedError) {
    return <div className="rounded-xl border border-red-200 bg-red-50 p-5 text-red-800">Could not load pricing: {countryError?.message || allowedError?.message}</div>;
  }

  return (
    <div className="mx-auto max-w-5xl space-y-6">
      <div>
        <h1 className="text-2xl font-bold text-navy-900">Business Listing Fees</h1>
        <p className="mt-2 text-sm text-navy-600">Set a submission fee and an allowed Flutterwave currency for each country.</p>
      </div>
      <div className="space-y-4">
        {(countries || []).map((country: any) => {
          const fee = (fees || []).find((item: any) => item.country_code === country.code);
          const currencies = (allowed || []).filter((item: any) => item.country_code === country.code).map((item: any) => item.currency_code);
          return <FeeForm key={country.code} countryCode={country.code} countryName={country.name} currencies={currencies} currentFee={fee ? { currency_code: fee.currency_code, amount: Number(fee.amount), is_active: fee.is_active } : null} />;
        })}
      </div>
    </div>
  );
}