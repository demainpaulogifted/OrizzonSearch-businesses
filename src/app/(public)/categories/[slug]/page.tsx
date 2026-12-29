import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { siteUrl } from "@/lib/seo";
import { itemListJsonLd, breadcrumbJsonLd } from "@/lib/seo-rich";
import { cardPhoto } from "@/lib/business/card-photo";
import { ButtonLink } from "@/components/ui";

export const revalidate = 1800;

function title(slug: string) {
  return slug.split("-").filter(Boolean).map((w) => w[0].toUpperCase() + w.slice(1)).join(" ");
}

async function categoryBySlug(slug: string): Promise<{ name: string; slug: string } | null> {
  const supabase = await createClient();
  const { data } = await supabase
    .from("business_categories")
    .select("name,slug")
    .eq("slug", slug)
    .eq("is_active", true)
    .maybeSingle();
  return (data as { name: string; slug: string } | null) ?? null;
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params;
  const cat = await categoryBySlug(slug);
  if (!cat) return { title: "Category not found", robots: { index: false, follow: true } };
  return {
    title: `${cat.name} Businesses | OrizzonSearch`,
    description: `Browse published businesses in ${cat.name}: addresses, phone numbers, websites, opening hours and customer reviews on OrizzonSearch.`,
    alternates: { canonical: siteUrl(`/categories/${slug}`) },
  };
}

export default async function CategoryPage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const cat = await categoryBySlug(slug);
  if (!cat) notFound();

  const supabase = await createClient();
  const { data } = await supabase
    .from("businesses")
    .select("slug,name,tagline,logo_url,cover_image_url,verification_status,created_at,category:business_categories!inner(name,slug),primary_location:business_locations!inner(city,country_code,is_primary,publication_status,moderation_status)")
    .eq("publication_status", "published")
    .eq("moderation_status", "approved")
    .eq("category.slug", slug)
    .eq("primary_location.is_primary", true)
    .eq("primary_location.publication_status", "published")
    .eq("primary_location.moderation_status", "approved")
    .order("name")
    .limit(300);
  const rows = (data ?? []) as any[];
  const catName = cat.name || title(slug);

  return (
    <main className="mx-auto max-w-7xl px-4 py-8 lg:px-6">
      {rows.length > 0 && (
        <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(itemListJsonLd(`${catName} businesses`, rows.map((b) => `/${b.slug}`))) }} />
      )}
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(breadcrumbJsonLd([{ name: "Home", path: "/" }, { name: "Categories", path: "/categories" }, { name: catName, path: `/categories/${slug}` }])) }} />
      <nav className="text-xs text-navy-600">
        <Link href="/" className="hover:text-brand-700">Home</Link>
        <span className="mx-1">/</span>
        <Link href="/categories" className="hover:text-brand-700">Categories</Link>
        <span className="mx-1">/</span>
        <span className="text-navy-900">{catName}</span>
      </nav>
      <h1 className="mt-3 text-2xl font-extrabold text-navy-900 md:text-3xl">{catName}</h1>
      <p className="mt-2 text-sm text-navy-600">{rows.length} published {rows.length === 1 ? "business" : "businesses"} in this category.</p>
      {rows.length === 0 ? (
        <div className="mt-8 max-w-2xl rounded-xl border border-line bg-soft p-6">
          <p className="text-sm font-bold text-navy-900">No published businesses in {catName} yet.</p>
          <p className="mt-1 text-sm text-navy-600">
            New listings appear here automatically once they are published and approved. Be the first business in this category.
          </p>
          <div className="mt-4 flex flex-wrap gap-2">
            <ButtonLink href="/dashboard/businesses" size="sm">Add your business</ButtonLink>
            <ButtonLink href="/categories" variant="outlinePrimary" size="sm">Browse all categories</ButtonLink>
          </div>
        </div>
      ) : (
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
      )}
    </main>
  );
}