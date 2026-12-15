'use client';

import { useEffect } from 'react';
import { trackImpression, trackClick } from '@/lib/advertising';

interface AdSlotProps {
  ads: {
    campaignId: string;
    headline: string;
    description?: string;
    imageUrl?: string;
    ctaText?: string;
    destinationUrl: string;
  }[];
  placement: string;
  pageType: string;
}

export function AdSlot({ ads, placement, pageType }: AdSlotProps) {
  useEffect(() => {
    ads.forEach((ad) => {
      trackImpression(ad.campaignId, pageType, placement);
    });
  }, [ads, pageType, placement]);

  if (ads.length === 0) return null;

  return (
    <div className="ad-slot">
      {ads.map((ad) => (
        <a
          key={ad.campaignId}
          href={ad.destinationUrl}
          target="_blank"
          rel="noopener noreferrer sponsored"
          className="ad-item block p-4 border border-gray-200 rounded-lg bg-gray-50 hover:bg-gray-100 transition-colors"
          onClick={() => trackClick(ad.campaignId)}
        >
          <div className="flex items-center gap-4">
            {ad.imageUrl && (
              <img src={ad.imageUrl} alt={ad.headline} className="w-24 h-24 object-cover rounded" />
            )}
            <div className="flex-1">
              <p className="text-xs text-gray-500 mb-1">Sponsored</p>
              <h3 className="font-semibold text-navy-900">{ad.headline}</h3>
              {ad.description && <p className="text-sm text-navy-600 mt-1">{ad.description}</p>}
              {ad.ctaText && (
                <span className="inline-block mt-2 text-sm font-semibold text-brand-600">
                  {ad.ctaText} â†’
                </span>
              )}
            </div>
          </div>
        </a>
      ))}
    </div>
  );
}