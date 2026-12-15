-- Phase 2: performance indexes for search + discovery.
create index if not exists businesses_public_discovery_idx on public.businesses
  (publication_status, moderation_status, verification_status desc, created_at desc);

create index if not exists business_locations_public_discovery_idx on public.business_locations
  (publication_status, moderation_status, country_code, city);

-- PostGIS not installed; use simple lat/lng haversine. B-tree on lat/lng for bounding-box prefilter.
create index if not exists business_locations_coords_idx on public.business_locations
  (latitude, longitude) where latitude is not null and longitude is not null;

-- Category slug lookup
create index if not exists business_categories_slug_idx on public.business_categories(slug);

-- Fast slug lookup for /biz/[slug]
create index if not exists businesses_slug_idx on public.businesses(slug);

-- Near-me queries: bounding box prefilter handled via lat/lng index above.
-- Exact distance computed in SQL with haversine, no external geo dependency.