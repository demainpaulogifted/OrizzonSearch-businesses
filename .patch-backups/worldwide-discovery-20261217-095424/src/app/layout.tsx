import type { Metadata } from "next";
import { siteUrl } from "@/lib/seo";
import type { Metadata, Viewport } from "next";
import { Inter } from "next/font/google";
import "./globals.css";
import { ToastProvider } from "@/components/toast";
import { SiteHeader } from "@/components/layout/site-header";
import { SiteFooter } from "@/components/layout/site-footer";
import { MobileBottomNav } from "@/components/layout/mobile-bottom-nav";

const inter = Inter({ subsets: ["latin"], variable: "--font-inter", display: "swap" });

export const metadata: Metadata = {
  metadataBase: new URL(siteUrl("/")),
  title: { default: "OrizzonSearch Business — Discover Local Businesses Near You", template: "%s | OrizzonSearch Business" },
  description: "OrizzonSearch Business is where people discover local businesses near them: search businesses near me, browse verified profiles with ratings, reviews, photos and opening hours, and list your business online — the discovery layer beyond Google Business Profile and Google Merchant Center.",
  keywords: ["OrizzonSearch Business", "orizzon search business", "discover local businesses", "business near me", "businesses near me", "Google Business Profile", "Google Business Profile alternative", "Google Merchant Center", "where can people discover my business", "how can people discover my business online", "list my business online", "local business directory Nigeria", "local business directory USA", "Discover Businesses in Lagos", "Discover Businesses in Abuja", "Discover Businesses in Enugu"],
  applicationName: "OrizzonSearch Business",
  alternates: { canonical: "/" },
  openGraph: { type: "website", siteName: "OrizzonSearch Business", title: "OrizzonSearch Business — Discover Local Businesses Near You", description: "Discover Businesses in Nigeria, USA, Enugu, Lagos, Arizona, California, Canada, Mexico, United Kingdom and everywhere else — powered by real submitted businesses.", url: siteUrl("/") },
  twitter: { card: "summary_large_image", title: "OrizzonSearch Business", description: "Discover local businesses near you and get your business discovered online." },
  robots: { index: true, follow: true, googleBot: { index: true, follow: true, "max-image-preview": "large", "max-snippet": -1 } },
  category: "business directory",
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
  themeColor: "#0b1f3a",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={inter.variable}>
      <body className="font-sans">
        <ToastProvider>
          <div className="flex min-h-dvh flex-col pb-[calc(4rem+env(safe-area-inset-bottom))] lg:pb-0">
            <SiteHeader />
            <main className="flex-1">{children}</main>
            <SiteFooter />
          </div>
          <MobileBottomNav />
        </ToastProvider>
      </body>
    </html>
  );
}