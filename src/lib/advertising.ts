import { createClient } from '@/lib/supabase/server';

export interface AdSlot {
  campaignId: string;
  headline: string;
  description?: string;
  imageUrl?: string;
  ctaText?: string;
  destinationUrl: string;
}

export async function resolveAds(
  placement: string,
  context: {
    country?: string;
    state?: string;
    city?: string;
    category?: string;
    searchQuery?: string;
    businessId?: string;
  }
): Promise<AdSlot[]> {
  const supabase = await createClient();

  // Check if business has competitor protection
  if (context.businessId) {
    const { data: hasProtection } = await supabase.rpc('has_competitor_protection', {
      business_id: context.businessId,
    });

    if (hasProtection) {
      return []; // No competing ads
    }
  }

  // Get active campaigns for this placement
  const { data: campaigns, error } = await supabase
    .from('ad_campaigns')
    .select(`
      id,
      headline,
      description,
      image_url,
      cta_text,
      destination_url,
      priority,
      frequency_cap
    `)
    .eq('status', 'active')
    .lte('start_date', new Date().toISOString())
    .gte('end_date', new Date().toISOString())
    .order('priority', { ascending: false })
    .limit(10);

  if (error || !campaigns) return [];

  // Filter by targeting
  const filtered: AdSlot[] = [];

  for (const campaign of campaigns) {
    const { data: targeting, error: targetError } = await supabase
      .from('ad_targeting')
      .select('target_type, target_value')
      .eq('campaign_id', campaign.id);

    if (targetError || !targeting) continue;

    let matches = true;

    for (const target of targeting) {
      if (target.target_type === 'country' && context.country && target.target_value !== context.country) {
        matches = false;
        break;
      }
      if (target.target_type === 'state' && context.state && target.target_value !== context.state) {
        matches = false;
        break;
      }
      if (target.target_type === 'city' && context.city && target.target_value !== context.city) {
        matches = false;
        break;
      }
      if (target.target_type === 'category' && context.category && target.target_value !== context.category) {
        matches = false;
        break;
      }
      if (target.target_type === 'search' && context.searchQuery && !context.searchQuery.toLowerCase().includes(target.target_value.toLowerCase())) {
        matches = false;
        break;
      }
    }

    if (matches) {
      filtered.push({
        campaignId: campaign.id,
        headline: campaign.headline,
        description: campaign.description,
        imageUrl: campaign.image_url,
        ctaText: campaign.cta_text,
        destinationUrl: campaign.destination_url,
      });
    }
  }

  return filtered.slice(0, 3); // Max 3 ads per slot
}

export async function trackImpression(campaignId: string, pageType: string, placement: string): Promise<void> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();

  await supabase.from('ad_impressions').insert({
    campaign_id: campaignId,
    user_id: user?.id || null,
    page_type: pageType,
    placement,
  });
}

export async function trackClick(campaignId: string): Promise<void> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();

  await supabase.from('ad_clicks').insert({
    campaign_id: campaignId,
    user_id: user?.id || null,
  });
}