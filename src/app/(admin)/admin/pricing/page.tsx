import type { Metadata } from "next";
import { createClient } from "@/lib/supabase/server";
import { FeeForm } from "./fee-form";
import { PlanPriceForm } from "./plan-price-form";

export const metadata: Metadata = { title: "Pricing Settings" };

export default async function PricingPage() {
  const supabase = await createClient();
  const db = supabase as any;
  const [countriesResult, allowedResult, feesResult, plansResult] = await Promise.all([
    db.from("countries").select("code,name,currency_code").eq("is_active", true).order("name"),
    db.from("flutterwave_country_currencies").select("country_code,currency_code").order("currency_code"),
    db.from("listing_fee_prices").select("country_code,currency_code,amount,is_active"),
    db.from("business_plans").select("id,tier,country_code,currency_code,name,description,price_amount,duration_days,location_capacity,is_active").order("country_code").order("tier"),
  ]);
  if (countriesResult.error || allowedResult.error || feesResult.error || plansResult.error) {
    return <div className="rounded-xl border border-red-200 bg-red-50 p-5 text-red-800">Could not load pricing: {countriesResult.error?.message || allowedResult.error?.message || feesResult.error?.message || plansResult.error?.message}</div>;
  }
  const countries = countriesResult.data ?? [];
  const allowed = allowedResult.data ?? [];
  const plans = plansResult.data ?? [];
  return (
    <div className="mx-auto max-w-6xl space-y-10">
      <section className="space-y-5">
        <div><h1 className="text-2xl font-bold text-navy-900">Listing fees</h1><p className="mt-2 text-sm text-navy-600">Set the one-time submission fee and Flutterwave currency for each country.</p></div>
        {countries.map((country: any) => {
          const fee = (feesResult.data ?? []).find((item: any) => item.country_code === country.code);
          const countryCurrencies = allowed.filter((item: any) => item.country_code === country.code).map((item: any) => item.currency_code);
          return <FeeForm key={country.code} countryCode={country.code} countryName={country.name} currencies={countryCurrencies} currentFee={fee ? { currency_code: fee.currency_code, amount: Number(fee.amount), is_active: fee.is_active } : null} />;
        })}
      </section>
      <section className="space-y-5 border-t border-line pt-8">
        <div><h2 className="text-2xl font-bold text-navy-900">Business plan pricing</h2><p className="mt-2 text-sm text-navy-600">All merchant plan prices, currencies, durations, location limits and active states are controlled here. Checkout reads the saved database amount; merchants cannot submit a price.</p></div>
        <PlanPriceForm countries={countries} currencyOptions={allowed} />
        <div className="space-y-3">
          {plans.map((plan: any) => <PlanPriceForm key={plan.id} plan={{ ...plan, price_amount: Number(plan.price_amount) }} countries={countries} currencyOptions={allowed} />)}
          {plans.length === 0 && <p className="rounded-xl border border-dashed border-line p-5 text-sm text-navy-600">No business plans found. Add the first plan above.</p>}
        </div>
      </section>
    </div>
  );
}