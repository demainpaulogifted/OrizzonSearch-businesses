import { createClient } from '@/lib/supabase/server';
import Link from 'next/link';

export default async function AdminAdvertisingPage() {
  const supabase = await createClient();

  const { data: campaigns } = await supabase
    .from('ad_campaigns')
    .select('*, ad_targeting(*)')
    .order('created_at', { ascending: false });

  const { data: stats } = await supabase
    .from('ad_impressions')
    .select('campaign_id');

  const { data: clicks } = await supabase
    .from('ad_clicks')
    .select('campaign_id');

  const impressionsByCampaign = stats?.reduce((acc: any, curr: any) => {
    acc[curr.campaign_id] = (acc[curr.campaign_id] || 0) + 1;
    return acc;
  }, {}) || {};

  const clicksByCampaign = clicks?.reduce((acc: any, curr: any) => {
    acc[curr.campaign_id] = (acc[curr.campaign_id] || 0) + 1;
    return acc;
  }, {}) || {};

  return (
    <div className="p-6">
      <div className="flex justify-between items-center mb-6">
        <h1 className="text-2xl font-bold text-navy-900">Advertising Campaigns</h1>
        <Link
          href="/admin/advertising/new"
          className="px-4 py-2 bg-primary-600 text-white rounded-lg hover:bg-primary-700"
        >
          Create Campaign
        </Link>
      </div>

      <div className="space-y-4">
        {campaigns?.map((campaign) => (
          <div key={campaign.id} className="border border-line rounded-lg p-4">
            <div className="flex justify-between items-start">
              <div>
                <h3 className="font-semibold text-navy-900">{campaign.name}</h3>
                <p className="text-sm text-navy-600 mt-1">{campaign.headline}</p>
                <div className="flex gap-4 mt-2 text-xs text-navy-600">
                  <span>Status: <strong className="text-navy-900">{campaign.status}</strong></span>
                  <span>Budget: <strong className="text-navy-900">{campaign.budget || 'Unlimited'}</strong></span>
                  <span>
                    {new Date(campaign.start_date).toLocaleDateString()} - {new Date(campaign.end_date).toLocaleDateString()}
                  </span>
                </div>
              </div>
              <div className="text-right">
                <div className="text-sm text-navy-600">
                  <div>Impressions: <strong className="text-navy-900">{impressionsByCampaign[campaign.id] || 0}</strong></div>
                  <div>Clicks: <strong className="text-navy-900">{clicksByCampaign[campaign.id] || 0}</strong></div>
                </div>
              </div>
            </div>

            {campaign.ad_targeting.length > 0 && (
              <div className="mt-3 pt-3 border-t border-line">
                <p className="text-xs font-semibold text-navy-700 mb-1">Targeting:</p>
                <div className="flex flex-wrap gap-2">
                  {campaign.ad_targeting.map((target: any) => (
                    <span key={`${target.target_type}-${target.target_value}`} className="px-2 py-1 bg-soft rounded text-xs text-navy-700">
                      {target.target_type}: {target.target_value}
                    </span>
                  ))}
                </div>
              </div>
            )}

            <div className="mt-3 pt-3 border-t border-line flex gap-2">
              <Link
                href={`/admin/advertising/${campaign.id}`}
                className="px-3 py-1 text-sm bg-brand-600 text-white rounded hover:bg-brand-700"
              >
                Edit
              </Link>
              {campaign.status === 'draft' && (
                <button className="px-3 py-1 text-sm bg-green-600 text-white rounded hover:bg-green-700">
                  Activate
                </button>
              )}
              {campaign.status === 'active' && (
                <button className="px-3 py-1 text-sm bg-yellow-600 text-white rounded hover:bg-yellow-700">
                  Pause
                </button>
              )}
            </div>
          </div>
        ))}

        {(!campaigns || campaigns.length === 0) && (
          <div className="text-center py-12 text-navy-600">
            No campaigns yet. Create your first campaign to get started.
          </div>
        )}
      </div>
    </div>
  );
}
