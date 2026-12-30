import type { Metadata } from "next";
import Link from "next/link";
import Image from "next/image";
import { createClient } from "@/lib/supabase/server";
import { SectionHeader } from "@/components/ui";
import { photoForCategory } from "@/lib/demo-data";

export const metadata: Metadata = { alternates: { canonical: "/categories" }, title: "Business Categories - Browse the Directory", description: "Browse businesses by category: restaurants, shopping, health, real estate, technology, oil and gas, and more. Find verified local businesses in every industry on OrizzonSearch." };

const GRADIENTS: Record<string, string> = {
  "restaurants-food": "from-orange-600/80 to-rose-700/90",
  "shopping-retail": "from-pink-600/80 to-rose-700/90",
  "health-wellness": "from-red-600/80 to-rose-800/90",
  "real-estate": "from-brand-600/80 to-navy-900/90",
  "technology-it": "from-brand-700/80 to-primary-800/90",
  "education-training": "from-cyan-600/80 to-brand-800/90",
  automotive: "from-slate-700/80 to-navy-900/90",
  "business-services": "from-primary-700/80 to-navy-900/90",
  "travel-tourism": "from-sky-600/80 to-brand-800/90",
  "beauty-personal-care": "from-fuchsia-600/80 to-purple-900/90",
  "fashion-clothing": "from-violet-600/80 to-purple-900/90",
  "home-furniture": "from-amber-600/80 to-orange-900/90",
  "electronics-gadgets": "from-blue-600/80 to-indigo-900/90",
  "media-publishing": "from-indigo-600/80 to-slate-900/90",
  "arts-entertainment": "from-purple-600/80 to-pink-900/90",
  "sports-fitness": "from-emerald-600/80 to-teal-900/90",
  "agriculture-farming": "from-lime-600/80 to-green-900/90",
  "construction-building": "from-stone-600/80 to-navy-900/90",
  "legal-services": "from-slate-600/80 to-navy-900/90",
  "finance-insurance": "from-teal-600/80 to-cyan-900/90",
  "logistics-delivery": "from-orange-600/80 to-amber-900/90",
  "hotels-lodging": "from-sky-600/80 to-indigo-900/90",
  "events-occasions": "from-rose-600/80 to-fuchsia-900/90",
  "photography-videography": "from-zinc-600/80 to-slate-900/90",
  "cleaning-services": "from-cyan-600/80 to-blue-900/90",
  "religious-organizations": "from-amber-700/80 to-yellow-950/90",
  "non-profit-ngo": "from-green-600/80 to-emerald-900/90",
  "government-public-services": "from-blue-700/80 to-navy-950/90",
  "pet-services": "from-orange-500/80 to-rose-800/90",
  "beauty-salons-spas": "from-pink-500/80 to-purple-900/90",
  "bars-nightlife": "from-violet-700/80 to-indigo-950/90",
  "cafes-bakeries": "from-amber-500/80 to-orange-900/90",
  "pharmacies": "from-teal-500/80 to-cyan-900/90",
  "hospitals-clinics": "from-red-600/80 to-rose-950/90",
};

export default async function CategoriesPage() {
  const supabase = await createClient();
  const { data: cats } = await supabase
    .from("business_categories")
    .select("id,name,slug,image_url,sort_order")
    .eq("is_active", true)
    .order("sort_order");

  return (
    <div className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <SectionHeader title="Browse by category" subtitle="Find businesses in every industry" />
      <div className="grid grid-cols-2 gap-3 md:grid-cols-3 lg:grid-cols-4">
        {(cats ?? []).map((c) => {
          const photo = photoForCategory(c.slug as string, c.image_url as string | null);
          const gradient = GRADIENTS[c.slug as string] ?? "from-brand-700/80 to-primary-900/90";
          return (
            <Link key={c.id} id={c.slug as string} href={`/search?categoryId=${c.id}`} className="group">
              <div className="relative flex h-36 items-end overflow-hidden rounded-xl p-4 md:h-44">
                <Image
                  src={photo}
                  alt={c.name as string}
                  fill
                  sizes="(max-width:768px) 50vw, 25vw"
                  className="object-cover transition-transform duration-300 group-hover:scale-105"
                />
                <div className={`absolute inset-0 bg-gradient-to-t ${gradient}`} aria-hidden />
                <span className="relative z-10 text-sm font-extrabold text-white drop-shadow md:text-base">
                  {c.name as string}
                </span>
              </div>
            </Link>
          );
        })}
      </div>
    </div>
  );
}