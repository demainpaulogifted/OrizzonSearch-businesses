-- PETAN 30 research update. Additive only.
-- DOES NOT modify owner_id, claim_status, directory_payment_status, submission_status,
-- moderation_status, verification_status, publication_status, or directory_data_status.
alter table public.businesses
  add column if not exists services text[] not null default '{}',
  add column if not exists industries text[] not null default '{}',
  add column if not exists google_rating numeric(2,1),
  add column if not exists google_review_count integer,
  add column if not exists google_maps_url text,
  add column if not exists research_sources jsonb not null default '[]'::jsonb,
  add column if not exists research_notes text,
  add column if not exists image_source_url text,
  add column if not exists last_researched_at timestamptz;

update public.businesses set
  description = $d$Accelerated Compact Energy Solutions Limited (ACES) is a wholly indigenous Nigerian oil and gas company delivering total-solutions engineering, maintenance and production services for oilfield asset development and optimisation. Since 2012 it has provided integrated field development, well intervention and production optimisation across subsurface, drilling & completion, engineering & procurement and project management disciplines, plus technical manpower supply.$d$,
  tagline = $d$Indigenous total-solutions oilfield engineering, well intervention and production optimisation$d$,
  meta_description = left($d$Accelerated Compact Energy Solutions Limited (ACES) - indigenous Nigerian oilfield engineering, well intervention, production optimisation and asset management since 2012.$d$,160),
  services = ARRAY[$d$Oilfield development & asset management$d$,$d$Total-package rig & well intervention$d$,$d$Petroleum engineering services$d$,$d$Production optimisation$d$,$d$Engineering & procurement$d$,$d$Project management$d$,$d$Technical manpower supply$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = $d$https://www.aces-ng.com$d$,
  research_sources = $j$[{"label":"Official website (legacy content)","url":"https://www.acesltd-ng.com"},{"label":"Official website","url":"https://www.aces-ng.com"},{"label":"Directory listing (address)","url":"https://ng.worldorgs.com/catalog/port-harcourt/oil-_and_-natural-gas-company/acceleratedcompactenergysolutionslimited"}]$j$::jsonb,
  research_notes = $d$aces-ng.com is the primary official domain (indexed); acesltd-ng.com is a legacy site. Founded 2012 per official site. Google Business Profile not verified - rating/count left blank.$d$,
  last_researched_at = now()
where slug = 'accelerated-compact-energy-solutions-limited';

update public.businesses set
  description = $d$Additional Oilfield Services Limited (AOSL) is an indigenous oilfield services company established in October 2004, specialising in slickline and well intervention services for Nigeria's oil and gas industry. Its capabilities span well completion and re-completion, wellhead maintenance across land, swamp and offshore locations, workshop testing/repair of SCSSVs and valves, production testing and gas-lift optimisation, electric-line services and downhole equipment supply.$d$,
  tagline = $d$Slickline, well intervention and wellhead maintenance specialists since 2004$d$,
  meta_description = left($d$Additional Oilfield Services Limited (AOSL) - slickline, well intervention, wellhead maintenance, workshop repair, production testing and gas-lift optimisation.$d$,160),
  services = ARRAY[$d$Slickline & well intervention$d$,$d$Well completion / re-completion$d$,$d$Wellhead maintenance (land/swamp/offshore)$d$,$d$Workshop testing, repair & redressing (SCSSV, valves)$d$,$d$Production testing & gas-lift optimisation$d$,$d$Electric-line services$d$,$d$Downhole plugs, SCSSVs & accessories supply$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = $d$https://www.additionaloilfield.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.additionaloilfield.com"},{"label":"Company overview","url":"https://www.zoominfo.com/c/additional-oilfield-services-nigeria-ltd/447053926"}]$j$::jsonb,
  research_notes = $d$Official site lists HQ in Warri with a Port Harcourt branch; the PETAN directory lists 97B Rumuogba Housing Estate, Port Harcourt. Confirm primary location before changing it. Possible alias: Additional Oilfield Services Nigeria Limited. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'additional-oilfield-services-limited';

update public.businesses set
  description = $d$Aftrac Limited is an ISO 9001:2015 certified oil and gas service company operating since 1998, delivering production monitoring and well testing services to the upstream sector in West Africa. From its Port Harcourt headquarters (3,200+ m2 yard, testing bay, warehouse and training centre), with a Bonny Island yard and Lagos liaison office, it provides well testing, early production facilities, sand management, effluent water treatment, DNV baskets/containers and procurement, installation & commissioning.$d$,
  tagline = $d$ISO 9001:2015 well testing, early production facilities and sand management$d$,
  meta_description = left($d$Aftrac Limited - ISO 9001:2015 certified well testing, early production facilities, sand management and effluent treatment since 1998, Port Harcourt.$d$,160),
  services = ARRAY[$d$Well testing$d$,$d$Early production facilities (EPF)$d$,$d$Sand management$d$,$d$Effluent water treatment$d$,$d$DNV baskets & containers$d$,$d$Procurement, installation & commissioning$d$,$d$Production monitoring$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = $d$https://www.aftrac.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.aftrac.com"},{"label":"LinkedIn","url":"https://www.linkedin.com/company/aftrac-ltd"}]$j$::jsonb,
  research_notes = $d$Phone +234 803 307 0870 and address 1 Nkpogu Road, Trans-Amadi confirmed on official site. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'aftrac-limited';

update public.businesses set
  description = $d$Alpha Integrated Energy Services Limited is a 100% Nigerian-owned oil and gas service company registered in November 2002, providing value-added filtration, wellbore clean-up and solids-control services to multinational and indigenous E&P operators. It is ISO 9001:2015 compliant and offers advanced two-stage tank cleaning, wellbore cleanout tool services and fluid filtration using its Tough Boy tool range.$d$,
  tagline = $d$Filtration, wellbore clean-up and solids-control services$d$,
  meta_description = left($d$Alpha Integrated Energy Services Limited - Nigerian filtration, wellbore clean-out, solids control and advanced tank cleaning for oil & gas since 2002.$d$,160),
  services = ARRAY[$d$Fluid filtration services$d$,$d$Wellbore clean-out tool services$d$,$d$Solids control$d$,$d$Advanced 2-stage tank cleaning / sludge evacuation$d$,$d$Well intervention support$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = $d$https://www.alphanigeria.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.alphanigeria.com"},{"label":"Tank cleaning service page","url":"https://alphanigeria.com/tank-cleaning-2/"}]$j$::jsonb,
  research_notes = $d$Registered Nov 2002. Official address Plot 305A Danjuma Drive, Trans-Amadi; some directories list 268 Trans-Amadi - confirm. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'alpha-integrated-energy-services-limited';

update public.businesses set
  description = $d$ANA Industries Limited is a Nigerian oilfield services company specialising in drilling-fluid chemicals and drilling-fluid engineering for upstream operations, based in the Trans-Amadi industrial area of Port Harcourt.$d$,
  tagline = $d$Drilling-fluid chemicals and engineering$d$,
  meta_description = left($d$ANA Industries Limited - drilling-fluid chemicals and drilling-fluid engineering services, Trans-Amadi, Port Harcourt.$d$,160),
  services = ARRAY[$d$Drilling-fluid chemicals$d$,$d$Drilling-fluid engineering$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = null,
  research_sources = $j$[{"label":"PETAN membership directory","url":"https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf"}]$j$::jsonb,
  research_notes = $d$Official website anaindustrieslimited.com was unreachable at research time. Details are directory-sourced; confirm website, contacts and full service scope. No image available. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'ana-industries-limited';

update public.businesses set
  description = $d$Ansett Integrated Services Limited is a technologically advanced independent provider of core analysis services, equipped for routine core analysis measurement and petrophysical laboratory work supporting reservoir evaluation. It operates within the Ansett group alongside Ansett Industries and Ansett Diagnostic Hospital.$d$,
  tagline = $d$Independent core analysis and petrophysical laboratory services$d$,
  meta_description = left($d$Ansett Integrated Services Limited - routine core analysis, petrophysical laboratory and reservoir-fluid services, Port Harcourt.$d$,160),
  services = ARRAY[$d$Routine core analysis$d$,$d$Petrophysical laboratory services$d$,$d$Reservoir-fluid analysis$d$,$d$Coring services$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = $d$https://www.ansettgroup.com$d$,
  research_sources = $j$[{"label":"Official group website","url":"https://www.ansettgroup.com"}]$j$::jsonb,
  research_notes = $d$Group site also covers Ansett Diagnostic Hospital and Ansett Industries (separate entities - do not merge). Confirm direct phone/email for the oilfield unit. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'ansett-integrated-services-limited';

update public.businesses set
  description = $d$A-Plus Resources Limited is a Nigerian engineering and service provider specialising in engineering, construction, maintenance and procurement for the oil and gas sector. Its capabilities include fire and gas detection/extinguishing systems, instrumentation and control systems, tank cleaning/sludge evacuation and general maintenance services.$d$,
  tagline = $d$Fire & gas detection, instrumentation and engineering maintenance$d$,
  meta_description = left($d$A-Plus Resources Limited - fire & gas detection, instrumentation & control, tank cleaning and engineering maintenance for oil & gas, Port Harcourt.$d$,160),
  services = ARRAY[$d$Fire & gas detection / extinguishing systems$d$,$d$Instrumentation & control systems$d$,$d$Tank cleaning / sludge evacuation$d$,$d$Engineering, construction & maintenance$d$,$d$Procurement$d$],
  industries = ARRAY[$d$Oil & gas$d$,$d$Public & private sector infrastructure$d$],
  image_source_url = $d$https://www.aplusresources.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.aplusresources.com"}]$j$::jsonb,
  research_notes = $d$Services confirmed on official site. Confirm direct phone/email. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'a-plus-resources-limited';

update public.businesses set
  description = $d$Atlantic Bluewater Services Limited is an indigenous oil and gas servicing company incorporated in 2001, certified to ISO 9001:2015 and API Q1 (9th edition). It delivers fabrication/welding and corrosion control, in-situ machining (flange facing and bolt management), pipeline repair and mechanical services, with over 22 years of experience in unitised and pre-assembled systems.$d$,
  tagline = $d$Fabrication, in-situ machining, corrosion control and pipeline repair$d$,
  meta_description = left($d$Atlantic Bluewater Services Limited - ISO 9001:2015 & API Q1 fabrication, in-situ machining, corrosion control and pipeline repair since 2001.$d$,160),
  services = ARRAY[$d$Fabrication / welding & corrosion control$d$,$d$In-situ machining (flange facing, bolt management)$d$,$d$Pipeline repair & maintenance$d$,$d$Mechanical services (design, install, repair)$d$],
  industries = ARRAY[$d$Oil & gas$d$,$d$Power$d$],
  image_source_url = $d$https://www.atlanticbluewater.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.atlanticbluewater.com"}]$j$::jsonb,
  research_notes = $d$Phone +234 805 709 9966 and email enquiry@atlanticbluewater.com confirmed on official site. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'atlantic-bluewater-services-limited';

update public.businesses set
  description = $d$Ashbard Energy Company Limited provides expert support services to the oil and gas industry spanning well services (well testing, e-line/slickline, dewaxing and stimulation), valve supply/repair/maintenance, non-destructive testing (NDT), intelligent pigging/pipeline support and corrosion monitoring, plus procurement and technical manpower.$d$,
  tagline = $d$Well services, valves, NDT, intelligent pigging and corrosion monitoring$d$,
  meta_description = left($d$Ashbard Energy Company Limited - well services, valve maintenance, NDT, intelligent pigging and corrosion monitoring, Port Harcourt.$d$,160),
  services = ARRAY[$d$Well services (testing, e-line/slickline, dewaxing, stimulation)$d$,$d$Valve supply, repair & maintenance$d$,$d$Non-destructive testing (NDT)$d$,$d$Intelligent pigging / pipeline support$d$,$d$Corrosion monitoring$d$,$d$Procurement & technical manpower$d$],
  industries = ARRAY[$d$Oil & gas$d$,$d$Power & electricity$d$],
  public_phones = array_append(public_phones, $d$+234 908 142 0853$d$),
  image_source_url = $d$https://www.ashbardenergy.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.ashbardenergy.com"}]$j$::jsonb,
  research_notes = $d$Official site lists 18 Chief Nwuke Street (directory has 18A) and a 24/7 line +234 908 142 0853 (added). Confirm primary address. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'ashbard-energy-company-limited';

update public.businesses set
  description = $d$Atlantic Fluids & Integrated Services Limited (AFIS) provides drilling-fluids systems, chemicals and engineering, solids control and brine filtration, waste management and marine equipment services to the oil and gas industry. It also runs the AFIS Training School offering basic mud-engineering training.$d$,
  tagline = $d$Drilling fluids, solids control, brine filtration and waste management$d$,
  meta_description = left($d$Atlantic Fluids & Integrated Services (AFIS) - drilling fluids, chemicals & engineering, solids control, brine filtration, waste management and marine equipment.$d$,160),
  services = ARRAY[$d$Drilling fluids systems$d$,$d$Drilling chemicals & engineering$d$,$d$Solids control & brine filtration$d$,$d$Waste management$d$,$d$Marine equipment$d$,$d$Mud-engineering training (AFIS Training School)$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  primary_phone = $d$+234 815 729 3322$d$,
  public_phones = ARRAY[$d$+234 815 729 3322$d$],
  image_source_url = $d$https://www.atlanticfluids.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.atlanticfluids.com"}]$j$::jsonb,
  research_notes = $d$Current phone +234 815 729 3322 taken from official site; earlier directory numbers superseded/unverified. Confirm address and admin@atlanticfluids.com email. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'atlantic-fluids-integrated-services-limited';

update public.businesses set
  description = $d$Benkline Nigeria Limited is an oilfield service company providing pumps and rotating/static equipment services, HVAC systems and packaged units, procurement, workshop and facility-maintenance services, plus local and international manpower. It partners with leading OEMs and has been recognised by the NCDMB for capacity to manufacture pumps for modular refineries.$d$,
  tagline = $d$Pumps, rotating equipment, HVAC and oilfield manpower services$d$,
  meta_description = left($d$Benkline Nigeria Limited - pumps & rotating equipment, HVAC, procurement, workshop, facility maintenance and manpower for oil & gas, Port Harcourt.$d$,160),
  services = ARRAY[$d$Pumps & rotating / static equipment services$d$,$d$HVAC systems & packaged units$d$,$d$Procurement services$d$,$d$Workshop services$d$,$d$Facility maintenance$d$,$d$Manpower (local / international)$d$],
  industries = ARRAY[$d$Oil & gas$d$],
  website = $d$https://benklineltd.com$d$,
  public_emails = ARRAY[$d$admin@benklineltd.com$d$],
  image_source_url = $d$https://benklineltd.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://benklineltd.com"},{"label":"Related entity record","url":"https://b2bhint.com/en/company/ng/benkline-engineering-services-limited--RC-490398"}]$j$::jsonb,
  research_notes = $d$Website corrected to benklineltd.com and email to admin@benklineltd.com (official site). Address: No. 4 Mina Close, Off Evo Crescent, GRA Phase 2. Possible related/duplicate entity Benkline Engineering Services Ltd (RC-490398, inactive) - confirm, do not auto-merge. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'benkline-nigeria-limited';

update public.businesses set
  description = $d$B.G. Technical Limited (BGT) is an indigenous pipeline and well services company incorporated in 1988, executing its first oil & gas project for SPDC at Forcados in 1995. ISO 9001:2015 compliant, it provides pipeline & process services, pipeline construction, inline inspection (including the LINALOG MFL technology acquired from NDT Global), upstream chemicals and facility cleaning, pig manufacturing, production enhancement, wireline logging and wellhead/facility protection.$d$,
  tagline = $d$Pipeline & well services, inline inspection (LINALOG) and wireline$d$,
  meta_description = left($d$B.G. Technical Limited (BGT) - pipeline & process services, construction, LINALOG inline inspection, pig manufacturing, wireline and wellhead protection since 1988.$d$,160),
  services = ARRAY[$d$Pipeline & process services$d$,$d$Pipeline construction$d$,$d$Inline inspection (LINALOG MFL)$d$,$d$Upstream chemicals & facility cleaning$d$,$d$Pig manufacturing$d$,$d$Production enhancement$d$,$d$Wireline / open-hole logging$d$,$d$Wellhead & facility protection$d$],
  industries = ARRAY[$d$Oil & gas (upstream, midstream)$d$,$d$Marginal field operators$d$,$d$EPC / EPCI$d$],
  image_source_url = $d$https://www.bgtechnical.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.bgtechnical.com"}]$j$::jsonb,
  research_notes = $d$Services and history confirmed on official site. Confirm current phone/email. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'b-g-technical-limited';

update public.businesses set
  description = $d$Catobi Nigeria Enterprises Limited is an ISO 9001 certified company specialising in pressure testing, calibration and recertification of oil & gas equipment, valve assembly/maintenance/supply, pipeline intervention (including hot tapping and double-block-and-bleed), fabric maintenance/corrosion control, equipment hire, freight forwarding/logistics and technical training. It has delivered projects for Shell/SPDC, Agip/NAOC and SNEPCo.$d$,
  tagline = $d$Valves, pipeline intervention, calibration and fabric maintenance$d$,
  meta_description = left($d$Catobi Nigeria Enterprises Limited - ISO 9001 valve services, pipeline intervention, calibration/recertification, fabric maintenance, logistics and training.$d$,160),
  services = ARRAY[$d$Valve assembly, maintenance, supply & testing$d$,$d$Pipeline intervention / hot tapping / pressure testing$d$,$d$Calibration & recertification of oil & gas equipment$d$,$d$Fabric maintenance & corrosion control (AAI)$d$,$d$Equipment hire$d$,$d$Freight forwarding & logistics$d$,$d$Flange management$d$,$d$Sand / grit blasting$d$,$d$Rig refurbishment & life extension$d$,$d$Technical training$d$],
  industries = ARRAY[$d$Oil & gas$d$],
  image_source_url = $d$https://www.catobi.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.catobi.com"}]$j$::jsonb,
  research_notes = $d$Official site uses 'Enterprises' (plural) vs directory 'Enterprise' - confirm legal name. Site phone +234 208 430 3067 has unusual format - confirm; directory +234 84 303 067 retained. Address 25/27 Nembe Street, Rumuibekwe confirmed. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'catobi-nigeria-enterprise-limited';

update public.businesses set
  description = $d$Ce-Stalong Resources Limited is a Nigerian oilfield services company providing fabrication, flowline installation and industrial maintenance services, based off the Eleme-Onne Road in the Port Harcourt area.$d$,
  tagline = $d$Fabrication, flowline installation and industrial maintenance$d$,
  meta_description = left($d$Ce-Stalong Resources Limited - fabrication, flowline installation and industrial maintenance, Port Harcourt.$d$,160),
  services = ARRAY[$d$Fabrication$d$,$d$Flowline installation$d$,$d$Industrial maintenance$d$],
  industries = ARRAY[$d$Oil & gas$d$],
  image_source_url = null,
  research_sources = $j$[{"label":"PETAN membership directory","url":"https://www.petan.org/wp-content/uploads/2026/01/PETAN-Membership-Directory.pdf"}]$j$::jsonb,
  research_notes = $d$Official website ce-stalong.com was unreachable at research time. Directory-sourced; confirm website, contacts and full service scope. No image available. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'ce-stalong-resources-limited';

update public.businesses set
  description = $d$Chairborne Global Services Limited provides dredging and land reclamation, offshore support, maritime security (escort and guard services) and technical manpower, with offices in Lagos (Victoria Island) and Port Harcourt (GRA Phase 2). Its projects include river dredging, crane supply and underwater pipe removal.$d$,
  tagline = $d$Dredging, offshore support, maritime security and manpower$d$,
  meta_description = left($d$Chairborne Global Services Limited - dredging & land reclamation, offshore support, maritime security, cranes and technical manpower; Lagos & Port Harcourt.$d$,160),
  services = ARRAY[$d$Dredging & land reclamation$d$,$d$Offshore support$d$,$d$Maritime security (escort / guard)$d$,$d$Crane supply & heavy lifting$d$,$d$Technical manpower$d$,$d$Installation & commissioning$d$],
  industries = ARRAY[$d$Oil & gas$d$,$d$Maritime$d$,$d$Construction$d$],
  primary_phone = $d$+234 906 243 6650$d$,
  public_phones = ARRAY[$d$+234 906 243 6650$d$,$d$+234 906 243 6665$d$],
  image_source_url = $d$https://www.chairbornegsl.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.chairbornegsl.com"}]$j$::jsonb,
  research_notes = $d$Phones updated from official site: Lagos +234 906 243 6650, PH +234 906 243 6665 (directory's 6651 not shown on site). Address 55/57 Apara Road, GRA Phase 2 confirmed. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'chairborne-global-services-limited';

update public.businesses set
  description = $d$Charkin Maritime and Offshore Safety Centre (CMOSC) is an indigenous marine, oil and gas training establishment providing basic and advanced STCW courses, offshore emergency response and control training/certification. Its facilities include OPITO-approved free-fall and twin-fall lifeboat simulators, full-mission bridge, ASD and fast-rescue-boat simulators, dynamic positioning, ECDIS, crane operations, welding/fabrication and NDT training.$d$,
  tagline = $d$STCW maritime and OPITO offshore safety training$d$,
  meta_description = left($d$Charkin Maritime and Offshore Safety Centre - STCW, OPITO lifeboat/bridge/ASD simulators, dynamic positioning, ECDIS, crane, welding & NDT training, Port Harcourt.$d$,160),
  services = ARRAY[$d$STCW maritime training$d$,$d$Offshore emergency response / OPITO courses$d$,$d$Dynamic positioning training$d$,$d$Lifeboat / bridge / ASD / FRB simulators$d$,$d$ECDIS$d$,$d$Crane operations$d$,$d$Welding & fabrication / NDT$d$,$d$Work at height$d$],
  industries = ARRAY[$d$Maritime$d$,$d$Oil & gas$d$],
  website = $d$https://charkincentre.com$d$,
  public_emails = ARRAY[$d$info@charkincentre.com$d$],
  image_source_url = $d$https://charkincentre.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://charkincentre.com"}]$j$::jsonb,
  research_notes = $d$Website corrected to charkincentre.com; email info@charkincentre.com. Related entities: Charkin Maritime Academy, Charkin Global Concept, Charkrew Manning Services (do not merge). Confirm phone and Km 4 East-West Road address. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'charkin-maritime-and-offshore-safety-limited';

update public.businesses set
  description = $d$Chesroc Nigeria Limited is a foremost indigenous ISO 9001:2015 certified company providing field production solutions, oil and gas engineering and platform operations & maintenance services from its Trans-Amadi base in Port Harcourt.$d$,
  tagline = $d$Field production solutions and platform operations & maintenance$d$,
  meta_description = left($d$Chesroc Nigeria Limited - ISO 9001:2015 field production solutions, oil & gas engineering and platform operations & maintenance, Port Harcourt.$d$,160),
  services = ARRAY[$d$Oil & gas engineering$d$,$d$Platform operations & maintenance$d$,$d$Field production solutions$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = null,
  research_sources = $j$[{"label":"LinkedIn","url":"https://ec.linkedin.com/company/chesroc-nigeria-limited"},{"label":"Company profile","url":"https://www.africa2trust.com/B2BAfrica/nigeria/industrial/manufacturing-industries/chesroc-nigeria-limited-ng/Profile/AboutUs/1/6/71907/3"}]$j$::jsonb,
  research_notes = $d$chesroc.com unreachable at research time; ISO 9001:2015 and services per LinkedIn. Confirm website, phone and email. No image available. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'chesroc-nigeria-limited';

update public.businesses set
  description = $d$Ciscon Services Limited is an oilfield service company with over 35 years of experience delivering tubular running, well completions, API-certified machine shop/fabrication, mudlogging/geological services, downhole tools and fishing, and conductor piling (IHC S-90 hydro-hammer). It serves operators across Africa and the Middle East including TotalEnergies, Renaissance (ex-SPDC), SNEPCo, Chevron, Seplat and NNPC E&P.$d$,
  tagline = $d$Tubular running, completions, mudlogging and conductor piling$d$,
  meta_description = left($d$Ciscon Services Limited - tubular running, well completions, API machine shop, mudlogging, downhole tools/fishing and conductor piling; 35+ years.$d$,160),
  services = ARRAY[$d$Tubular running (casing/tubing)$d$,$d$Well completions$d$,$d$Machine shop & fabrication (API-certified)$d$,$d$Mudlogging / geological services$d$,$d$Downhole tools & fishing$d$,$d$Conductor piling$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = $d$https://www.cisconservices.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.cisconservices.com"}]$j$::jsonb,
  research_notes = $d$Services and client list confirmed on official site. Confirm current phone/email and Km 14 Aba/PH Expressway address. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'ciscon-services-limited';

update public.businesses set
  description = $d$De-Coon Services Limited is an engineering, procurement, installation and commissioning (EPIC) company delivering rotating-equipment and industrial solutions across onshore, swamp and offshore environments. Its capabilities cover motors/drives, turbines/generators, pumps/compressors, vacuum systems, electrical submersible pumps, marine services, load-bank testing, filtration and technical manpower, with OEM-certified technicians and ISO-aligned HSSE systems.$d$,
  tagline = $d$EPIC and rotating-equipment solutions for energy & industry$d$,
  meta_description = left($d$De-Coon Services Limited - EPIC, rotating equipment (motors, turbines, pumps, compressors), ESP, marine, load bank and filtration; Chevron/Shell/Agip/Total/Seplat.$d$,160),
  services = ARRAY[$d$EPIC / EPCM projects$d$,$d$Rotating equipment (motors, turbines, pumps, compressors)$d$,$d$Electrical submersible pumps$d$,$d$Marine services$d$,$d$Load bank services$d$,$d$Filtration & fluid management$d$,$d$Technical manpower / staffing$d$],
  industries = ARRAY[$d$Oil & gas$d$,$d$Industrial / power$d$],
  image_source_url = $d$https://www.de-coon.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.de-coon.com"}]$j$::jsonb,
  research_notes = $d$Phone +234 803 342 2880 confirmed on official site. Confirm Plot 11 Dr Peter Odili Road address and operations@de-coon.com email. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'de-coon-services-limited';

update public.businesses set
  description = $d$Dover Engineering Limited is a leading Nigerian oil & gas design and engineering services company, serving the industry since 2001 with 500+ staff. It was the first Nigerian engineering company to execute detailed engineering design of fixed offshore platforms, FEED of subsea production systems/deepwater FPSO umbilicals-flowlines-risers, and FEED of an LNG train in-country. Services include engineering design, project management, EPCM, operations & maintenance, technical consulting and manpower/training across oil & gas, power, infrastructure and environment sectors.$d$,
  tagline = $d$Oil & gas engineering design, EPCM, project management and O&M$d$,
  meta_description = left($d$Dover Engineering Limited - Nigerian oil & gas design since 2001; offshore/subsea FEED & DED, EPCM, project management, O&M and consulting; 500+ staff.$d$,160),
  services = ARRAY[$d$Engineering design (offshore, subsea, onshore, surface)$d$,$d$Project management$d$,$d$EPCM$d$,$d$Operations & maintenance$d$,$d$Technical consulting$d$,$d$Manpower resource management & training$d$],
  industries = ARRAY[$d$Oil & gas$d$,$d$Power$d$,$d$Infrastructure$d$,$d$Environment$d$],
  image_source_url = $d$https://www.doverengineering.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.doverengineering.com"},{"label":"Project page (history/staff)","url":"https://doverengineering.com/dover-projects/escravos-lagos-pipelines-system-project/"}]$j$::jsonb,
  research_notes = $d$Since 2001, 500+ staff per official project page. Confirm Louis House, 350 Aba Road address and phone/email. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'dover-engineering-limited';

update public.businesses set
  description = $d$Drillpet International Limited is a Nigerian drilling services company within the Hobark Group, specialising in directional drilling, logging-while-drilling (LWD)/measurement-while-drilling (MWD) and specialty mud-loss solutions.$d$,
  tagline = $d$Directional drilling, LWD/MWD and mud-loss solutions (Hobark Group)$d$,
  meta_description = left($d$Drillpet International Limited - directional drilling, LWD/MWD and specialty mud-loss solutions; a Hobark Group company, Port Harcourt.$d$,160),
  services = ARRAY[$d$Directional drilling$d$,$d$LWD / MWD (drilling & measurement)$d$,$d$Specialty mud-loss solutions$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = $d$https://www.hobarkintl.com$d$,
  research_sources = $j$[{"label":"Hobark Group website (lists Drillpet)","url":"https://www.hobarkintl.com"}]$j$::jsonb,
  research_notes = $d$Drillpet is a Hobark Group company; hobarkintl.com is the group website (not a mismatch). Confirm Drillpet-specific phone/email and 46 Ordinance Road address. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'drillpet-international-limited';

update public.businesses set
  description = $d$Drillog Petro-Dynamics Limited (PDL) is a 100% Nigerian drilling services company specialising in directional/horizontal drilling, rotary steerable drilling and LWD/MWD drilling-control services.$d$,
  tagline = $d$Directional, rotary steerable and LWD/MWD drilling services$d$,
  meta_description = left($d$Drillog Petro-Dynamics Limited (PDL) - 100% Nigerian directional/horizontal, rotary steerable and LWD/MWD drilling services, Port Harcourt.$d$,160),
  services = ARRAY[$d$Directional / horizontal drilling$d$,$d$Rotary steerable drilling$d$,$d$LWD / MWD / drilling control$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = null,
  research_sources = $j$[{"label":"Supplier profile","url":"https://www.worldoils.com/supplierdetails/168408"},{"label":"Industry press","url":"https://www.mining-technology.com/contractors/data//pressreleases/press4-28/"},{"label":"Service catalog (phone)","url":"https://1877-ng.all.biz/services"}]$j$::jsonb,
  research_notes = $d$drillogpdl.com unreachable at research time. Phone +234 704 308 3746 corroborated by Allbiz. Confirm website, address and email. No image available. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'drillog-petro-dynamics-limited';

update public.businesses set
  description = $d$DSV Pipetronix Limited is an indigenous oil and gas company providing innovative pipeline services since 1997, having inspected over 25,000 km of pipelines with 100+ employees. Services include pipeline cleaning, descaling, reinforcement, isolation and hot tapping, valve maintenance/repairs and procurement, supported by technical partners ROSEN, STATS and WELSPUN.$d$,
  tagline = $d$Pipeline inspection, cleaning, hot tapping and valve services$d$,
  meta_description = left($d$DSV Pipetronix Limited - pipeline cleaning, descaling, reinforcement, isolation/hot tapping and valve repair since 1997; 25,000+ km inspected.$d$,160),
  services = ARRAY[$d$Pipeline cleaning & descaling$d$,$d$Pipeline reinforcement$d$,$d$Pipeline isolation & hot tapping$d$,$d$Valve maintenance / repairs$d$,$d$Pipeline inspection$d$,$d$Procurement services$d$],
  industries = ARRAY[$d$Oil & gas (midstream / upstream)$d$],
  image_source_url = $d$https://www.dsvpipetronixng.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.dsvpipetronixng.com"}]$j$::jsonb,
  research_notes = $d$Services, history and partners confirmed on official site. Confirm 1 Rumuibekwe Road address and phone/email. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'dsv-pipetronix-limited';

update public.businesses set
  description = $d$DTN Integrated Services is an energy and industrial solutions provider delivering asset integrity management, corrosion management, EPC delivery and industrial maintenance. Its capabilities include risk-based inspection, predictive maintenance, shutdown/turnaround management, mechanical/electrical/instrumentation maintenance, chemical injection, cathodic protection and coating services, plus pipeline integrity, logistics, procurement and fabrication.$d$,
  tagline = $d$Asset integrity, corrosion management, EPC and industrial maintenance$d$,
  meta_description = left($d$DTN Integrated Services - asset integrity/RBI, corrosion management, EPC, industrial maintenance/shutdown/turnaround, pipeline integrity and logistics.$d$,160),
  services = ARRAY[$d$Asset integrity management / risk-based inspection$d$,$d$Corrosion management (monitoring, cathodic protection, coating)$d$,$d$EPC / EPCM delivery$d$,$d$Industrial maintenance / shutdown / turnaround$d$,$d$Pipeline integrity$d$,$d$Logistics, procurement & fabrication$d$],
  industries = ARRAY[$d$Oil & gas$d$,$d$Industrial / energy$d$],
  website = $d$https://www.dtnintegratedservices.com$d$,
  image_source_url = $d$https://www.dtnintegratedservices.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.dtnintegratedservices.com"}]$j$::jsonb,
  research_notes = $d$Website corrected to dtnintegratedservices.com (live; matches email domain). Confirm 179 Dr Frank Eke Road, Woji address and phone. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'dtn-integrated-services';

update public.businesses set
  description = $d$Elshcon Nigeria Limited, founded in 1990 and ISO 9001:2015 certified, is an integrated maritime logistics and fabrication/construction company servicing the energy and non-oil sectors. It provides steel fabrication/construction and maintenance (facilities & pipelines), inland and offshore marine vessel chartering (tugboats, barges, AHTs, PSVs, security/utility vessels), jetty and supply-base services, lifting solutions, shipbuilding/repair/dry-docking and anchors/deck/fendering solutions.$d$,
  tagline = $d$Maritime logistics, fabrication and supply-base services since 1990$d$,
  meta_description = left($d$Elshcon Nigeria Limited - ISO 9001:2015 maritime logistics, vessel chartering, fabrication/construction, jetty/supply base, lifting and ship repair since 1990.$d$,160),
  services = ARRAY[$d$Steel fabrication / construction & maintenance$d$,$d$Marine logistics & vessel chartering (inland/offshore)$d$,$d$Jetty & supply base services$d$,$d$Lifting solutions (cranes/forklifts)$d$,$d$Shipbuilding, ship repair & dry docking$d$,$d$Anchors, chains, deck & fendering solutions$d$],
  industries = ARRAY[$d$Oil & gas$d$,$d$Maritime$d$,$d$Energy / non-oil$d$],
  image_source_url = $d$https://www.elshcon.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.elshcon.com"}]$j$::jsonb,
  research_notes = $d$Services and ISO 9001:2015 confirmed on official site. Directory had no phone/email; confirm contact details and Deborah Lawson House, Abacha Road GRA Phase III address. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'elshcon-nigeria-limited';

update public.businesses set
  description = $d$Eunisell Limited (Eunisell Chemicals) is a leading African specialty chemicals and production-solutions company with decades of experience, providing oilfield and industrial chemicals, chemical blending and supply, laboratory/testing services and on-site production support. Its portfolio covers production, drilling, flow-assurance, pipeline-integrity and water-management chemicals, industrial process fluids, cleaning/hygiene and water-treatment solutions, plus fluid condition monitoring.$d$,
  tagline = $d$Specialty oilfield & industrial chemicals and production solutions$d$,
  meta_description = left($d$Eunisell Limited (Eunisell Chemicals) - oilfield & industrial specialty chemicals, blending/supply, laboratory testing, fluid monitoring and production support across Africa.$d$,160),
  services = ARRAY[$d$Oilfield chemicals (production, drilling, flow assurance, pipeline integrity, water management)$d$,$d$Industrial process fluids$d$,$d$Chemical blending & supply/distribution$d$,$d$Laboratory testing & fluid condition monitoring$d$,$d$Production support & technical services$d$,$d$Cleaning & hygiene / water treatment solutions$d$],
  industries = ARRAY[$d$Oil & gas (upstream, midstream, offshore, FPSO, refineries)$d$,$d$Manufacturing$d$,$d$Marine & offshore$d$,$d$Utilities / power$d$,$d$Food & beverage$d$,$d$Construction / infrastructure$d$],
  image_source_url = $d$https://www.eunisell.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.eunisell.com"},{"label":"Company profile (HQ)","url":"https://www.africa2trust.com/B2BAfrica/nigeria/industrial/manufacturing-industries/eunisell-limited-ng/Profile/AboutUs/1/6/72021/3"},{"label":"Facebook","url":"https://www.facebook.com/eunisell/"}]$j$::jsonb,
  research_notes = $d$HQ listed as Victoria Island, Lagos (africa2trust); directory lists Plot 49/51 Danjuma Drive, Port Harcourt - confirm primary location. Related entities: Eunisell Interlinked Plc, Eunisell Production Solutions (do not merge). GBP not verified.$d$,
  last_researched_at = now()
where slug = 'eunisell-limited';

update public.businesses set
  description = $d$Fairtex Nigeria Limited (Fairtex Integrated Services) is a private company incorporated in March 2003 providing professional services to the oil and gas upstream and downstream sectors. Its divisions cover global procurement, offshore/onshore construction & installation, general maintenance, inspection & NDT, marine support & asset integrity, electrical/instrumentation/control, pipeline management, hydraulic and hose management, environmental/laboratory support, rotating-equipment repair and heavy lifting/transportation.$d$,
  tagline = $d$Procurement, construction, inspection/NDT and marine asset integrity$d$,
  meta_description = left($d$Fairtex Nigeria Limited - procurement, offshore/onshore construction, inspection/NDT, marine/asset integrity, E&I/control, pipeline and heavy lifting since 2003.$d$,160),
  services = ARRAY[$d$Global procurement$d$,$d$Offshore/onshore construction & installation$d$,$d$Inspection & NDT$d$,$d$Marine support & asset integrity$d$,$d$Electrical, instrumentation & control$d$,$d$Pipeline management$d$,$d$Hydraulic & hose management$d$,$d$Environmental & laboratory support$d$,$d$Rotating equipment repair$d$,$d$Heavy lifting & transportation$d$,$d$General maintenance$d$],
  industries = ARRAY[$d$Oil & gas (upstream & downstream)$d$],
  image_source_url = $d$https://www.fairtex.com.ng$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.fairtex.com.ng"}]$j$::jsonb,
  research_notes = $d$Phones +234 809 954 2111 and emails info@/fairtex@fairtex.com.ng confirmed on official site. Alias: Fairtex Integrated Services Ltd. Confirm No. 1 Fairtex Avenue, Elelenwo address. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'fairtex-nigeria-limited';

update public.businesses set
  description = $d$Flosmart Energy Services Limited provides wireline and perforation (cased-hole logging), surface well testing, well completions, wellhead maintenance/engineering, corrosion monitoring and engineering/filtration services, with 85+ wells completed for 15+ E&P operators including HEOSL, Sterling Oil and Renaissance (ex-SPDC).$d$,
  tagline = $d$Wireline, well testing, completions and corrosion monitoring$d$,
  meta_description = left($d$Flosmart Energy Services Limited - wireline/perforation, surface well testing, completions, wellhead, corrosion monitoring and filtration; 85+ wells completed.$d$,160),
  services = ARRAY[$d$Wireline & perforation / cased-hole logging$d$,$d$Surface well testing$d$,$d$Well completions$d$,$d$Wellhead maintenance & engineering$d$,$d$Corrosion monitoring$d$,$d$Engineering & filtration$d$,$d$Gravel pack$d$],
  industries = ARRAY[$d$Oil & gas (upstream)$d$],
  image_source_url = $d$https://www.flosmart.com$d$,
  research_sources = $j$[{"label":"Official website","url":"https://www.flosmart.com"}]$j$::jsonb,
  research_notes = $d$Services confirmed on official site. Site lists +234 208 455 6523 (unusual format) - confirm; directory +234 803 492 2242 retained. Confirm Plot 88 Rivoc Road address. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'flosmart-energy-services-limited';

update public.businesses set
  description = $d$Felpet (Nig.) Limited is a contracting firm with over 20 years of experience in procurement, engineering, project installation and commissioning (EPIC) for oil and gas projects, supplying engineering materials, valves, fittings and structural steel.$d$,
  tagline = $d$EPIC contracting and engineering supplies for oil & gas$d$,
  meta_description = left($d$Felpet (Nig.) Limited - procurement, engineering, installation & commissioning (EPIC) and supply of valves, fittings and structural steel; 20+ years.$d$,160),
  services = ARRAY[$d$Procurement / engineering supplies$d$,$d$EPIC (engineering, procurement, installation, commissioning)$d$,$d$Valves, fittings & structural steel supply$d$],
  industries = ARRAY[$d$Oil & gas$d$,$d$Construction$d$],
  image_source_url = null,
  research_sources = $j$[{"label":"Company profile","url":"https://contactout.com/company/FELPET-NIGERIA-LIMITED-71434"},{"label":"Crunchbase","url":"https://www.crunchbase.com/organization/felpet-nigeria"},{"label":"Directory listing","url":"https://www.businesslist.com.ng/company/213319/felpet-nigeria-limited"}]$j$::jsonb,
  research_notes = $d$felpet.com unreachable at research time. Possible alias Felpet Nigeria Limited (RC-152455) - confirm, do not auto-merge. Addresses vary across directories (43 Apara Road vs 8 Wokogoloma St vs 37 Bodo Road) - confirm. No image available. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'felpet-nig-limited';

update public.businesses set
  description = $d$First Marine & Engineering Services Limited provides drilling, dredging, construction and marine logistics services, with operations in Port Harcourt and a Lagos office in Victoria Island.$d$,
  tagline = $d$Drilling, dredging, construction and marine logistics$d$,
  meta_description = left($d$First Marine & Engineering Services Limited - drilling, dredging, construction and marine logistics; Port Harcourt and Lagos.$d$,160),
  services = ARRAY[$d$Drilling$d$,$d$Dredging$d$,$d$Construction / civil engineering$d$,$d$Marine logistics$d$],
  industries = ARRAY[$d$Oil & gas$d$,$d$Maritime$d$,$d$Construction$d$],
  image_source_url = null,
  research_sources = $j$[{"label":"Directory listing","url":"https://www.goafricaonline.com/ng/921055-first-marine-and-engineering-services-limited"},{"label":"Company profile (Lagos office)","url":"https://www.africa2trust.com/B2B-CO/Objectives/nigeria/first-marine-and-engineering-services-limited-ng-Our-Objectives/1/6/72043/3/?l=1&c=6&sid=72043&glx=0&CatID=3"}]$j$::jsonb,
  research_notes = $d$firstmarineeng.com unreachable at research time. Lagos office 8A Oko Awo Street, Victoria Island per africa2trust; directory lists Km 184 Airport Road, Eliogbolo, Port Harcourt - confirm primary location and contacts. No image available. GBP not verified.$d$,
  last_researched_at = now()
where slug = 'first-marine-engineering-services-limited';

-- Address corrections with official-site evidence (locations only; statuses untouched)
update public.business_locations l set address_line1 = $d$No. 4 Mina Close, Off Evo Crescent, GRA Phase 2$d$
from public.businesses b where l.business_id = b.id and b.slug = 'benkline-nigeria-limited' and l.is_primary = true;
update public.business_locations l set address_line1 = $d$18 Chief Nwuke Street, Trans Amadi Industrial Layout$d$
from public.businesses b where l.business_id = b.id and b.slug = 'ashbard-energy-company-limited' and l.is_primary = true;
