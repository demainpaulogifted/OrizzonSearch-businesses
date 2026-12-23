-- OrizzonCart Marketplace data upgrades. EDIT the TODO values first, then run.
-- 1) Business extras (replace with your REAL numbers)
update public.businesses set
  whatsapp = '+2348035550120',          -- TODO: your real WhatsApp number
  founded_year = 2026,
  highlights = array['120+ verified stores','Ships nationwide','Responds in ~1 hour'],
  meta_description = 'OrizzonCart Marketplace - shop verified Nigerian stores across fashion, electronics, beauty and home essentials. Discover deals and order via WhatsApp.'
where slug = 'orizzoncart-marketplace-2';

-- 2) Open 24 hours (online marketplace)
delete from public.operating_hours
where business_id = (select id from public.businesses where slug = 'orizzoncart-marketplace-2');
insert into public.operating_hours (business_id, weekday, opens_at, closes_at, is_closed)
select id, d, '00:00', '23:59', false
from public.businesses, generate_series(0, 6) as d
where slug = 'orizzoncart-marketplace-2';

-- 3) Fix the phone (TODO: replace with the real number, international format)
-- update public.businesses set primary_phone = '+234 803 555 0120' where slug = 'orizzoncart-marketplace-2';