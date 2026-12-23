ALTER TABLE public.businesses
  ADD COLUMN IF NOT EXISTS subcategories text[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS specializations text[] NOT NULL DEFAULT '{}';
