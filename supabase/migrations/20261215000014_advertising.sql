-- Phase 4: Advertising infrastructure
create table ad_campaigns (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  advertiser_id uuid references auth.users(id) on delete cascade,
  headline text not null,
  description text,
  image_url text,
  video_url text,
  cta_text text,
  destination_url text not null,
  start_date timestamptz not null,
  end_date timestamptz not null,
  status text not null default 'draft' check (status in ('draft','scheduled','active','paused','expired')),
  budget numeric(12,2),
  priority integer default 1,
  frequency_cap integer default 5,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table ad_targeting (
  campaign_id uuid references ad_campaigns(id) on delete cascade,
  target_type text not null check (target_type in ('country','state','city','radius','category','search','event_category','page_type')),
  target_value text not null,
  primary key (campaign_id, target_type, target_value)
);

create table ad_impressions (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid references ad_campaigns(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  page_type text,
  placement text,
  impression_time timestamptz default now()
);

create table ad_clicks (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid references ad_campaigns(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  click_time timestamptz default now()
);

create table ad_placements (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  page_type text not null,
  placement_type text not null,
  max_ads integer default 1,
  created_at timestamptz default now()
);

insert into ad_placements (name, page_type, placement_type, max_ads) values
  ('homepage_top', 'homepage', 'banner', 1),
  ('homepage_between', 'homepage', 'inline', 2),
  ('search_feed', 'search', 'native', 5),
  ('business_profile_sidebar', 'business_profile', 'sidebar', 1),
  ('mobile_anchor', 'mobile', 'anchor', 1);

-- RLS
alter table ad_campaigns enable row level security;
alter table ad_targeting enable row level security;
alter table ad_impressions enable row level security;
alter table ad_clicks enable row level security;

create policy "Users can view own campaigns" on ad_campaigns for select using (advertiser_id = auth.uid() or is_admin());
create policy "Users can create own campaigns" on ad_campaigns for insert with check (advertiser_id = auth.uid());
create policy "Users can update own campaigns" on ad_campaigns for update using (advertiser_id = auth.uid() or is_admin());
create policy "Admin can manage all campaigns" on ad_campaigns for all using (is_admin());

create policy "Targeting viewable by campaign owner" on ad_targeting for select using (exists (select 1 from ad_campaigns where id = campaign_id and (advertiser_id = auth.uid() or is_admin())));
create policy "Targeting manageable by campaign owner" on ad_targeting for all using (exists (select 1 from ad_campaigns where id = campaign_id and (advertiser_id = auth.uid() or is_admin())));

create policy "Impressions insertable" on ad_impressions for insert with check (true);
create policy "Impressions viewable by campaign owner" on ad_impressions for select using (exists (select 1 from ad_campaigns where id = campaign_id and (advertiser_id = auth.uid() or is_admin())));

create policy "Clicks insertable" on ad_clicks for insert with check (true);
create policy "Clicks viewable by campaign owner" on ad_clicks for select using (exists (select 1 from ad_campaigns where id = campaign_id and (advertiser_id = auth.uid() or is_admin())));

-- Indexes
create index ad_campaigns_status_idx on ad_campaigns(status, start_date, end_date);
create index ad_impressions_campaign_time_idx on ad_impressions(campaign_id, impression_time);
create index ad_clicks_campaign_time_idx on ad_clicks(campaign_id, click_time);

-- Function to check if a business has competitor-ad protection
create or replace function has_competitor_protection(check_business_id uuid)
returns boolean as $$
  select exists (
    select 1
    from subscription_locations sl
    join subscriptions s on s.id = sl.subscription_id
    join business_plans p on p.id = s.plan_id
    join business_locations bl on bl.id = sl.business_location_id
    where bl.business_id = check_business_id
      and s.status = 'active'
      and s.expires_at > now()
      and p.tier in ('featured', 'growth', 'scaling')
  );
$$ language sql security definer;