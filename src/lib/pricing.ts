import { createClient } from '@/lib/supabase/server';

export type PriceableType = 'plan' | 'promotion' | 'ad_placement';

export interface PriceCalculation {
  basePrice: number;
  discount: number;
  finalPrice: number;
  currency: string;
  discountId?: string;
  discountCode?: string;
}

export async function calculatePrice(
  priceableType: PriceableType,
  priceableId: string,
  country: string,
  currency: string,
  discountCode?: string
): Promise<PriceCalculation> {
  const supabase = await createClient();

  // Get current price from price_history
  const { data: priceHistory, error: priceError } = await supabase
    .from('price_history')
    .select('price, currency')
    .eq('priceable_type', priceableType)
    .eq('priceable_id', priceableId)
    .lte('effective_from', new Date().toISOString())
    .or(`effective_to.is.null,effective_to.gte.${new Date().toISOString()}`)
    .order('effective_from', { ascending: false })
    .limit(1)
    .single();

  if (priceError || !priceHistory) {
    throw new Error(`Price not found for ${priceableType} ${priceableId}`);
  }

  const basePrice = Number(priceHistory.price);
  let discount = 0;
  let discountId: string | undefined;
  let discountCodeUsed: string | undefined;

  // Apply discount if code provided
  if (discountCode) {
    const { data: discountData, error: discountError } = await supabase
      .from('discounts')
      .select('*')
      .eq('code', discountCode)
      .eq('is_active', true)
      .lte('start_date', new Date().toISOString())
      .gte('end_date', new Date().toISOString())
      .or(`country_code.is.null,country_code.eq.${country}`)
      .or(`currency.is.null,currency.eq.${currency}`)
      .or(`eligible_product.eq.all,eligible_product.eq.${priceableType}`)
      .or(`usage_limit.is.null,used_count.lt.usage_limit`)
      .single();

    if (!discountError && discountData) {
      discountId = discountData.id;
      discountCodeUsed = discountData.code;

      if (discountData.discount_type === 'percentage') {
        discount = (basePrice * Number(discountData.discount_value)) / 100;
      } else {
        discount = Number(discountData.discount_value);
      }
    }
  }

  const finalPrice = Math.max(0, basePrice - discount);

  return {
    basePrice,
    discount,
    finalPrice,
    currency: priceHistory.currency,
    discountId,
    discountCode: discountCodeUsed,
  };
}

export async function recordPriceHistory(
  priceableType: PriceableType,
  priceableId: string,
  price: number,
  currency: string,
  effectiveFrom: Date
): Promise<void> {
  const supabase = await createClient();
  await supabase.from('price_history').insert({
    priceable_type: priceableType,
    priceable_id: priceableId,
    price,
    currency,
    effective_from: effectiveFrom.toISOString(),
  });
}