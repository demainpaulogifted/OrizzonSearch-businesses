-- Run once in Supabase Dashboard > SQL Editor.
-- Fixes the ltd -> Limited import corruption for ANA Industries.
-- Website verified against NOG/PETAN listings: anaindustriesltd.com
update public.businesses
set website = 'https://www.anaindustriesltd.com',
    public_emails = array['ana@anaindustriesltd.net']
where slug = 'ana-industries-limited';