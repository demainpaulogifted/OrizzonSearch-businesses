'use server';

import { createClient } from '@/lib/supabase/server';
import { revalidatePath } from 'next/cache';

export async function createCampaign(formData: FormData): Promise<{ success: boolean; error?: string }> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();

  if (!user) return { success: false, error: 'Unauthorized' };

  const name = formData.get('name') as string;
  const headline = formData.get('headline') as string;
  const description = formData.get('description') as string;
  const imageUrl = formData.get('imageUrl') as string;
  const videoUrl = formData.get('videoUrl') as string;
  const ctaText = formData.get('ctaText') as string;
  const destinationUrl = formData.get('destinationUrl') as string;
  const startDate = formData.get('startDate') as string;
  const endDate = formData.get('endDate') as string;
  const budget = formData.get('budget') as string;

  const { data, error } = await supabase
    .from('ad_campaigns')
    .insert({
      name,
      advertiser_id: user.id,
      headline,
      description,
      image_url: imageUrl,
      video_url: videoUrl,
      cta_text: ctaText,
      destination_url: destinationUrl,
      start_date: startDate,
      end_date: endDate,
      budget: budget ? parseFloat(budget) : null,
      status: 'draft',
    })
    .select()
    .single();

  if (error) return { success: false, error: error.message };

  revalidatePath('/admin/advertising');
  return { success: true };
}

export async function updateCampaignStatus(
  campaignId: string,
  status: 'draft' | 'scheduled' | 'active' | 'paused' | 'expired'
): Promise<{ success: boolean; error?: string }> {
  const supabase = await createClient();

  const { error } = await supabase
    .from('ad_campaigns')
    .update({ status })
    .eq('id', campaignId);

  if (error) return { success: false, error: error.message };

  revalidatePath('/admin/advertising');
  return { success: true };
}

export async function addCampaignTargeting(
  campaignId: string,
  targetType: string,
  targetValue: string
): Promise<{ success: boolean; error?: string }> {
  const supabase = await createClient();

  const { error } = await supabase
    .from('ad_targeting')
    .insert({
      campaign_id: campaignId,
      target_type: targetType,
      target_value: targetValue,
    });

  if (error) return { success: false, error: error.message };

  revalidatePath('/admin/advertising');
  return { success: true };
}

export async function removeCampaignTargeting(
  campaignId: string,
  targetType: string,
  targetValue: string
): Promise<{ success: boolean; error?: string }> {
  const supabase = await createClient();

  const { error } = await supabase
    .from('ad_targeting')
    .delete()
    .eq('campaign_id', campaignId)
    .eq('target_type', targetType)
    .eq('target_value', targetValue);

  if (error) return { success: false, error: error.message };

  revalidatePath('/admin/advertising');
  return { success: true };
}
