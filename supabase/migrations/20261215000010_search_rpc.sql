create or replace function public.search_businesses(
  p_q text default null, p_category uuid default null, p_country text default null,
  p_location text default null, p_lat double precision default null, p_lng double precision default null,
  p_radius int default null, p_verified boolean default false, p_open boolean default false,
  p_limit int default 12, p_offset int default 0
)
returns table (
  id uuid, name text, slug text, tagline text, logo_url text, cover_image_url text,
  category_name text, verification_status text, city text, country text,
  latitude double precision, longitude double precision, distance_km double precision,
  rating numeric, review_count int, total_count bigint
)
language sql stable security invoker set search_path = ''
as $$
  select b.id, b.name, b.slug, b.tagline, b.logo_url, b.cover_image_url,
    bc.name, b.verification_status::text, bl.city, bl.country_code, bl.latitude, bl.longitude,
    case when p_lat is not null and p_lng is not null and bl.latitude is not null and bl.longitude is not null then
      6371 * acos(least(1.0, cos(radians(p_lat))*cos(radians(bl.latitude))*cos(radians(bl.longitude)-radians(p_lng)) + sin(radians(p_lat))*sin(radians(bl.latitude))))
    end,
    coalesce(rv.avg_rating,0)::numeric(3,1), coalesce(rv.cnt,0)::int, count(*) over()
  from public.businesses b
  join public.business_locations bl on bl.business_id = b.id and bl.is_primary
    and bl.publication_status = 'published' and bl.moderation_status = 'approved'
  left join public.business_categories bc on bc.id = b.category_id
  left join lateral (
    select avg(r.rating) avg_rating, count(*) cnt from public.reviews r
    where r.business_id = b.id and r.moderation_status = 'approved'
  ) rv on true
  where b.publication_status = 'published' and b.moderation_status = 'approved'
    and (p_q is null or b.search_vector @@ plainto_tsquery('english', p_q))
    and (p_category is null or b.category_id = p_category)
    and (p_country is null or bl.country_code = p_country)
    and (p_location is null or bl.city ilike '%'||p_location||'%' or bl.state_region ilike '%'||p_location||'%' or b.name ilike '%'||p_location||'%')
    and (not p_verified or b.verification_status = 'verified')
    and (not p_open or exists (
      select 1 from public.operating_hours h where h.business_id = b.id
        and h.weekday = extract(dow from (now() at time zone 'UTC')) and not h.is_closed
        and h.opens_at <= (now() at time zone 'UTC')::time and h.closes_at >= (now() at time zone 'UTC')::time))
    and (p_lat is null or p_lng is null or p_radius is null or (
      bl.latitude is not null and bl.longitude is not null and
      6371 * acos(least(1.0, cos(radians(p_lat))*cos(radians(bl.latitude))*cos(radians(bl.longitude)-radians(p_lng)) + sin(radians(p_lat))*sin(radians(bl.latitude)))) <= p_radius))
  order by 13 asc nulls last, (b.verification_status = 'verified') desc, coalesce(rv.avg_rating,0) desc
  limit greatest(1, least(p_limit, 50)) offset greatest(0, p_offset)
$$;
grant execute on function public.search_businesses(text,uuid,text,text,double precision,double precision,int,boolean,boolean,int,int) to anon, authenticated;