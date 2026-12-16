export type HomeBusiness = {
  slug: string;
  name: string;
  category: string;
  location?: string;
  rating?: number;
  reviewsLabel?: string;
  photo: string;
  topRated?: boolean;
  verified?: boolean;
  featured?: boolean;
  sample?: boolean;
};

const U = (id: string, w = 600) =>
  `https://images.unsplash.com/${id}?auto=format&fit=crop&w=${w}&q=70`;

export const SKYLINE_PHOTO = U("photo-1477959858617-67f85cf4f1df", 1600);

export const CATEGORY_TILES = [
  { slug: "restaurants-food", name: "Restaurants & Food", short: "Restaurants", icon: "restaurants", color: "text-brand-600" },
  { slug: "shopping-retail", name: "Shopping & Retail", short: "Shopping", icon: "shopping", color: "text-pink-500" },
  { slug: "health-wellness", name: "Health & Wellness", short: "Health", icon: "health", color: "text-red-500" },
  { slug: "real-estate", name: "Real Estate & Property", short: "Real Estate", icon: "realestate", color: "text-brand-600" },
  { slug: "technology-it", name: "Technology & IT", short: "Technology", icon: "technology", color: "text-brand-600" },
  { slug: "education-training", name: "Education & Training", short: "Education", icon: "education", color: "text-brand-600" },
  { slug: "automotive", name: "Automotive & Services", short: "Automotive", icon: "automotive", color: "text-brand-600" },
  { slug: "business-services", name: "Business Services", short: "Business", icon: "business", color: "text-primary-600" },
  { slug: "travel-tourism", name: "Travel & Tourism", short: "Travel", icon: "travel", color: "text-brand-600" },
];

/** Fallback photos for category cards (all verified 200 OK on Unsplash). */
export const CATEGORY_PHOTO_BY_SLUG: Record<string, string> = {
  "restaurants-food": U("photo-1504674900247-0877df9cc836"),
  "shopping-retail": U("photo-1483985988355-763728e1935b"),
  "health-wellness": U("photo-1576091160399-112ba8d25d1d"),
  "real-estate": U("photo-1560518883-ce09059eeffa"),
  "technology-it": U("photo-1518770660439-4636190af475"),
  "education-training": U("photo-1503676260728-1c00da094a0b"),
  "automotive": U("photo-1492144534655-ae79c964c9d7"),
  "business-services": U("photo-1497366216548-37526070297c"),
  "travel-tourism": U("photo-1436491865332-7a61a109cc05"),
  "beauty-personal-care": U("photo-1522335789203-aabd1fc54bc9"),
  "fashion-clothing": U("photo-1445205170230-053b83016050"),
  "home-furniture": U("photo-1586023492125-27b2c045efd7"),
  "electronics-gadgets": U("photo-1498049794561-7780e7231661"),
  "media-publishing": U("photo-1478737270239-2f02b77fc618"),
  "arts-entertainment": U("photo-1511671782779-c97d3d27a1d4"),
  "sports-fitness": U("photo-1548199973-03cce0bbc87b"),
  "agriculture-farming": U("photo-1625246333195-78d9c38ad449"),
  "construction-building": U("photo-1503387762-592deb58ef4e"),
  "legal-services": U("photo-1589829545856-d10d557cf95f"),
  "finance-insurance": U("photo-1450101499163-c8848c66ca85"),
  "logistics-delivery": U("photo-1566576912321-d58ddd7a6088"),
  "hotels-lodging": U("photo-1566073771259-6a8506099945"),
  "events-occasions": U("photo-1492684223066-81342ee5ff30"),
  "photography-videography": U("photo-1452587925148-ce544e77e70d"),
  "cleaning-services": U("photo-1581578731548-c64695cc6952"),
  "religious-organizations": U("photo-1438032005730-c779502df39b"),
  "non-profit-ngo": U("photo-1559027615-cd4628902d4a"),
  "government-public-services": U("photo-1541872703-74c5e44368f9"),
  "pet-services": U("photo-1548199973-03cce0bbc87b"),
  "beauty-salons-spas": U("photo-1560066984-138dadb4c035"),
  "bars-nightlife": U("photo-1514933651103-005eec06c04b"),
  "cafes-bakeries": U("photo-1495474472287-4d71bcdd2085"),
  "pharmacies": U("photo-1576602976047-174e57a47881"),
  "hospitals-clinics": U("photo-1519494026892-80bbd2d6fd0d"),
};

export const DEFAULT_CATEGORY_PHOTO = U("photo-1497366216548-37526070297c");

export type PopularCategoryCard = {
  id?: string;
  slug: string;
  name: string;
  photo: string;
};

export const POPULAR_CATEGORY_CARDS: PopularCategoryCard[] = [
  { slug: "restaurants-food", name: "Food & Dining", photo: CATEGORY_PHOTO_BY_SLUG["restaurants-food"] },
  { slug: "shopping-retail", name: "Shopping", photo: CATEGORY_PHOTO_BY_SLUG["shopping-retail"] },
  { slug: "health-wellness", name: "Healthcare", photo: CATEGORY_PHOTO_BY_SLUG["health-wellness"] },
  { slug: "real-estate", name: "Real Estate", photo: CATEGORY_PHOTO_BY_SLUG["real-estate"] },
  { slug: "technology-it", name: "Technology", photo: CATEGORY_PHOTO_BY_SLUG["technology-it"] },
  { slug: "education-training", name: "Education", photo: CATEGORY_PHOTO_BY_SLUG["education-training"] },
  { slug: "automotive", name: "Automotive", photo: CATEGORY_PHOTO_BY_SLUG["automotive"] },
  { slug: "business-services", name: "Business Services", photo: CATEGORY_PHOTO_BY_SLUG["business-services"] },
  { slug: "travel-tourism", name: "Travel", photo: CATEGORY_PHOTO_BY_SLUG["travel-tourism"] },
  { slug: "beauty-personal-care", name: "Beauty", photo: CATEGORY_PHOTO_BY_SLUG["beauty-personal-care"] },
  { slug: "fashion-clothing", name: "Fashion", photo: CATEGORY_PHOTO_BY_SLUG["fashion-clothing"] },
  { slug: "hotels-lodging", name: "Hotels", photo: CATEGORY_PHOTO_BY_SLUG["hotels-lodging"] },
  { slug: "sports-fitness", name: "Fitness", photo: CATEGORY_PHOTO_BY_SLUG["sports-fitness"] },
  { slug: "cafes-bakeries", name: "Cafes", photo: CATEGORY_PHOTO_BY_SLUG["cafes-bakeries"] },
];

export function photoForCategory(slug: string, imageUrl?: string | null): string {
  if (imageUrl) return imageUrl;
  return CATEGORY_PHOTO_BY_SLUG[slug] ?? DEFAULT_CATEGORY_PHOTO;
}
export const FEATURED_BUSINESSES: HomeBusiness[] = [
  { slug: "bella-foods-restaurant", name: "Bella Foods Restaurant", category: "Restaurant", location: "Lagos, Nigeria", rating: 4.8, reviewsLabel: "1.2k", photo: U("photo-1517248135467-4c7edcad34c4"), topRated: true, verified: true, featured: true, sample: true },
  { slug: "medicare-health-clinic", name: "Medicare Health Clinic", category: "Health Clinic", location: "Abuja, Nigeria", rating: 4.7, reviewsLabel: "850", photo: U("photo-1586773860418-d37222d8fce3"), verified: true, featured: true, sample: true },
  { slug: "trendy-fashion-hub", name: "Trendy Fashion Hub", category: "Fashion Store", location: "Lagos, Nigeria", rating: 4.6, reviewsLabel: "720", photo: U("photo-1441986300917-64674bd600d8"), featured: true, sample: true },
  { slug: "techpro-solutions", name: "TechPro Solutions", category: "IT Services", location: "Port Harcourt, Nigeria", rating: 4.7, reviewsLabel: "590", photo: U("photo-1496181133206-80ce9b88a853"), verified: true, featured: true, sample: true },
];

export const MORE_BUSINESSES: HomeBusiness[] = [
  { slug: "abuja-grand-hotel", name: "Abuja Grand Hotel", category: "Hotel", location: "Abuja, Nigeria", rating: 4.7, reviewsLabel: "203", photo: U("photo-1566073771259-6a8506099945"), verified: true, sample: true },
  { slug: "peak-fitness-arena", name: "Peak Fitness Arena", category: "Fitness", location: "Lagos, Nigeria", rating: 4.5, reviewsLabel: "51", photo: U("photo-1534438327276-14e5300c3a48"), sample: true },
  { slug: "glow-beauty-spa", name: "Glow Beauty Spa", category: "Beauty & Spa", location: "Enugu, Nigeria", rating: 4.9, reviewsLabel: "67", photo: U("photo-1540555700478-4be289fbecef"), verified: true, sample: true },
  { slug: "swift-auto-care", name: "Swift Auto Care", category: "Automotive", location: "Abuja, Nigeria", rating: 4.4, reviewsLabel: "38", photo: U("photo-1503376780353-7e6692767b70"), sample: true },
  { slug: "prime-properties", name: "Prime Properties", category: "Real Estate", location: "Lagos, Nigeria", rating: 4.6, reviewsLabel: "88", photo: U("photo-1560518883-ce09059eeffa"), verified: true, sample: true },
  { slug: "proledger-consulting", name: "ProLedger Consulting", category: "Business Services", location: "Lagos, Nigeria", rating: 4.6, reviewsLabel: "44", photo: U("photo-1497366216548-37526070297c"), sample: true },
  { slug: "city-supermarket", name: "City Supermarket", category: "Shopping", location: "Port Harcourt, Nigeria", rating: 4.3, reviewsLabel: "120", photo: U("photo-1604719312566-8912e9227c6a"), sample: true },
  { slug: "bright-minds-academy", name: "Bright Minds Academy", category: "Education", location: "Enugu, Nigeria", rating: 4.8, reviewsLabel: "95", photo: U("photo-1523050854058-8df90110c9f1"), verified: true, sample: true },
];

export const POPULAR_SEARCHES = ["Restaurants", "Medical Clinics", "Real Estate", "Fashion Stores", "Tech Services"];

export const HERO_LOCATIONS = ["Lagos", "Abuja", "Enugu", "Port Harcourt", "Accra", "London", "New York"];
