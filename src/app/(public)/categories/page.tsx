import type { Metadata } from "next";
import Link from "next/link";
import Image from "next/image";
import { createClient } from "@/lib/supabase/server";
import { Card, SectionHeader } from "@/components/ui";

export const metadata: Metadata = { title: "Categories" };

const GRADIENTS: Record<string, string> = {
  "restaurants-food": "from-orange-500 to-rose-500",
  "shopping-retail": "from-pink-500 to-rose-500",
  "health-wellness": "from-red-500 to-rose-600",
  "real-estate": "from-brand-500 to-navy-700",
  "technology-it": "from-brand-600 to-primary-600",
  "education-training": "from-cyan-500 to-brand-600",
  automotive: "from-slate-600 to-navy-700",
  "business-services": "from-primary-600 to-navy-700",
  "travel-tourism": "from-sky-500 to-brand-600",
};

export default async function CategoriesPage() {
  const supabase = await createClient();
  const { data: cats } = await supabase
    .from("business_categories").select("*").eq("is_active", true).order("sort_order");

  return (
    <div className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <SectionHeader title="Browse by category" subtitle="Find businesses in every industry" />
      <div className="grid grid-cols-2 gap-3 md:grid-cols-3 lg:grid-cols-4">
        {(cats ?? []).map((c) => (
          <Link key={c.id} id={c.slug} href={`/search?categoryId=${c.id}`} className="group">
            <div className={`relative flex h-36 items-end overflow-hidden rounded-xl bg-gradient-to-br p-4 md:h-44 ${GRADIENTS[c.slug] ?? "from-brand-600 to-primary-600"}`}>
              {c.image_url && (
                <Image src={c.image_url} alt="" fill className="object-cover opacity-40" sizes="(max-width:768px) 50vw, 25vw" />
              )}
              <span className="relative z-10 text-sm font-extrabold text-white md:text-base">{c.name}</span>
            </div>
          </Link>
        ))}
      </div>
    </div>
  );
}