import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { siteUrl } from "@/lib/seo";
import { cardPhoto } from "@/lib/business/card-photo";

export const revalidate = 1800;

function title(slug: string) {
  return slug.split("-").filter(Boolean).map((w) => w[0].toUpperCase() + w.slice(1)).join(" ");
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params;
  return {
    title: `${title(slug)} Businesses | OrizzonSearch`,
    description: `Browse published businesses in ${title(slug)}.`,
    alternates: { canonical: siteUrl(`/categories/${slug}`) },
  };
}

export default async function CategoryPage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const supabase = await createClient();
  const { data } = await supabase
    .from("businesses")
    .select("slug,name,tagline,logo_url,cover_image_url,verification_status,created_at,category:business_categories!inner(name,slug),primary_location:business_locations!inner(city,country_code,is_primary,publication_status,moderation_status)")
    .eq("publication_status", "published")
    .eq("moderation_status", "approved")
    .limit(300);
  const rows = (data ?? []).filter((b: any) =>
    b.category?.slug === slug &&
    (b.primary_location ?? []).some((l: any) => l.is_primary && l.publication_status === "published" && l.moderation_status === "approved")
  );
  if (rows.length === 0) notFound();
  const catName = (rows[0] as any).category?.name ?? title(slug);
  return (
    <main className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      <nav className="text-xs text-navy-600">
        <Link href="/" className="hover:text-brand-700">Home</Link>
        <span className="mx-1">/</span>
        <Link href="/categories" className="hover:text-brand-700">Categories</Link>
        <span className="mx-1">/</span>
        <span className="text-navy-900">{catName}</span>
      </nav>
      <h1 className="mt-3 text-2xl font-extrabold text-navy-900 md:text-3xl">{catName}</h1>
      <p className="mt-2 text-sm text-navy-600">{rows.length} published {rows.length === 1 ? "business" : "businesses"} in this category.</p>
      <div className="mt-6 grid grid-cols-2 gap-4 md:grid-cols-3 xl:grid-cols-4">
        {rows.map((b: any) => {
          const loc = (b.primary_location ?? []).find((l: any) => l.is_primary);
          const photo = cardPhoto(b.logo_url, b.cover_image_url, b.created_at);
          return (
            <Link key={b.slug} href={`/${b.slug}`} className="group overflow-hidden rounded-xl border border-line bg-white transition hover:shadow-md">
              <div className="relative h-36 bg-soft">
                {photo ? (
                  <>
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={photo} alt={b.name} className="size-full object-cover" />
                  </>
                ) : null}
              </div>
              <div className="p-3">
                <p className="line-clamp-1 text-sm font-bold text-navy-900 group-hover:text-brand-700">{b.name}</p>
                <p className="mt-0.5 line-clamp-1 text-xs text-navy-600">{[loc?.city, loc?.country_code].filter(Boolean).join(", ") || catName}</p>
              </div>
            </Link>
          );
        })}
      </div>
    </main>
  );
}
