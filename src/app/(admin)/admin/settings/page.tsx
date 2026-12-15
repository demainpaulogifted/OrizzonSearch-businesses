import { createClient } from '@/lib/supabase/server';
import { Settings, Globe, CreditCard } from 'lucide-react';

export default async function AdminSettingsPage() {
  const supabase = await createClient();
  const { data: countries } = await supabase
    .from('countries').select('*, country_payment_gateways(*)').order('code');

  return (
    <div>
      <h1 className="text-3xl font-extrabold text-navy-900 mb-8">Platform Settings</h1>
      <div className="bg-white rounded-xl p-6 shadow-sm border border-line">
        <div className="flex items-center gap-3 mb-4">
          <Globe className="size-6 text-primary-600" />
          <h2 className="text-xl font-bold text-navy-900">Country & Payment Gateways</h2>
        </div>
        <div className="space-y-4">
          {countries?.map(country => {
            const gateways = (country.country_payment_gateways as any[]) || [];
            return (
              <div key={country.id} className="border border-line rounded-lg p-4">
                <div className="flex items-center justify-between mb-3">
                  <div>
                    <h3 className="font-semibold text-navy-900">{country.name}</h3>
                    <p className="text-sm text-navy-600">{country.code} - {country.currency_code}</p>
                  </div>
                  <span className="px-3 py-1 rounded-full text-xs font-semibold">{country.is_active ? 'Active' : 'Inactive'}</span>
                </div>
                <div className="flex flex-wrap gap-2">
                  {gateways.map(gw => (
                    <div key={gw.id} className="flex items-center gap-2 px-3 py-2 bg-navy-50 rounded-lg">
                      <CreditCard className="size-4 text-primary-600" />
                      <span className="text-sm font-medium text-navy-900">{gw.gateway}</span>
                      <span className="text-xs px-2 py-0.5 rounded">{gw.is_enabled ? 'Enabled' : 'Disabled'}</span>
                    </div>
                  ))}
                </div>
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
}


