-- PETAN logo retry + note corrections (company-specific imagery from official sites).
update public.businesses set logo_url='/business-images/ansett-integrated-services-limited.png', image_source_url='https://www.ansettgroup.com' where slug='ansett-integrated-services-limited';
update public.businesses set logo_url='/business-images/atlantic-bluewater-services-limited.png', image_source_url='https://www.atlanticbluewater.com' where slug='atlantic-bluewater-services-limited';
update public.businesses set logo_url='/business-images/ashbard-energy-company-limited.png', image_source_url='https://www.ashbardenergy.com' where slug='ashbard-energy-company-limited';
update public.businesses set logo_url='/business-images/ce-stalong-resources-limited.png', image_source_url='https://www.ce-stalong.com' where slug='ce-stalong-resources-limited';
update public.businesses set logo_url='/business-images/chairborne-global-services-limited.png', image_source_url='https://www.chairbornegsl.com' where slug='chairborne-global-services-limited';
update public.businesses set logo_url='/business-images/chesroc-nigeria-limited.svg', image_source_url='http://www.chesroc.com' where slug='chesroc-nigeria-limited';
update public.businesses set logo_url='/business-images/de-coon-services-limited.png', image_source_url='https://www.de-coon.com' where slug='de-coon-services-limited';
update public.businesses set logo_url='/business-images/dsv-pipetronix-limited.ico', image_source_url='https://www.dsvpipetronixng.com' where slug='dsv-pipetronix-limited';
update public.businesses set logo_url='/business-images/drillpet-international-limited.png', image_source_url='https://www.hobarkintl.com' where slug='drillpet-international-limited';
update public.businesses set research_notes='felpet.com responded to a direct fetch (logo retrieved from the official site). Possible alias Felpet Nigeria Limited (RC-152455) - confirm, do not auto-merge. Addresses vary across directories (43 Apara Road vs 8 Wokogoloma St vs 37 Bodo Road) - confirm. GBP not verified.' where slug='felpet-nig-limited';
update public.businesses set research_notes='firstmarineeng.com responded to a direct fetch (logo retrieved from the official site). Lagos office 8A Oko Awo Street, Victoria Island per africa2trust; directory lists Km 184 Airport Road, Eliogbolo, Port Harcourt - confirm primary location and contacts. GBP not verified.' where slug='first-marine-engineering-services-limited';

