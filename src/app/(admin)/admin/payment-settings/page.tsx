import { createClient } from '@/lib/supabase/server';

export default async function PaymentSettingsPage() {
  const supabase = await createClient();

  const { data: gateways } = await supabase
    .from('payment_gateways')
    .select('*, payment_credentials(credential_type)')
    .order('country_code');

  const countries = ['NG', 'GH', 'GB', 'US'];
  const providers = ['paystack', 'flutterwave', 'stripe', 'paypal'];

  return (
    <div className="p-6">
      <h1 className="text-2xl font-bold text-navy-900 mb-6">Payment Gateway Settings</h1>

      <div className="space-y-6">
        {countries.map((country) => (
          <div key={country} className="border border-line rounded-lg p-4">
            <h2 className="text-lg font-semibold text-navy-900 mb-4">
              {country === 'NG' ? 'Nigeria' : country === 'GH' ? 'Ghana' : country === 'GB' ? 'United Kingdom' : 'United States'}
            </h2>

            <div className="space-y-3">
              {providers.map((provider) => {
                const gateway = gateways?.find((g) => g.country_code === country && g.provider === provider);
                const hasCredentials = gateway?.payment_credentials.length > 0;

                return (
                  <div key={provider} className="flex items-center justify-between p-3 bg-soft rounded">
                    <div>
                      <p className="font-medium text-navy-900 capitalize">{provider}</p>
                      <p className="text-xs text-navy-600">
                        {gateway?.is_enabled ? 'âœ“ Enabled' : 'âœ— Disabled'} |
                        Credentials: {hasCredentials ? 'âœ“ Configured' : 'âœ— Missing'}
                      </p>
                    </div>
                    <div className="flex gap-2">
                      <button className="px-3 py-1 text-sm bg-brand-600 text-white rounded hover:bg-brand-700">
                        Configure
                      </button>
                      <button className="px-3 py-1 text-sm border border-line rounded hover:bg-white">
                        {gateway?.is_enabled ? 'Disable' : 'Enable'}
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}