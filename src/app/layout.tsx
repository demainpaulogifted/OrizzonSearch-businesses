import type { Metadata, Viewport } from "next";
import { Inter } from "next/font/google";
import "./globals.css";
import { ToastProvider } from "@/components/toast";
import { SiteHeader } from "@/components/layout/site-header";
import { SiteFooter } from "@/components/layout/site-footer";
import { MobileBottomNav } from "@/components/layout/mobile-bottom-nav";
import { getSiteUrl } from "@/lib/env";

const inter = Inter({ subsets: ["latin"], variable: "--font-inter", display: "swap" });
const siteUrl = getSiteUrl();

export const metadata: Metadata = {
  metadataBase: (() => { try { return new URL(siteUrl); } catch { return new URL("http://localhost:3000"); } })(),
  title: {
    default: "OrizzonSearch Business | Business Directory - Find Businesses Near You",
    template: "%s | OrizzonSearch Business",
  },
  description:
    "OrizzonSearch is an online business directory. Find businesses near you - shops, restaurants, services and professionals with reviews, hours and directions. List your business and get discovered online.",
  applicationName: "OrizzonSearch Business",
  icons: {
    icon: [
      { url: "/favicon.ico", sizes: "any" },
      { url: "/icon.png", type: "image/png" },
    ],
    shortcut: "/favicon.ico",
    apple: [{ url: "/apple-icon.png", type: "image/png" }],
  },
  alternates: { canonical: "/" },
  openGraph: {
    type: "website",
    siteName: "OrizzonSearch Business",
    url: siteUrl,
    title: "OrizzonSearch Business | Business Directory - Find Businesses Near You",
    description: "Online business directory. Find businesses near you, browse by city and category, read reviews and list your business.",
    images: [
      {
        url: "/og-image.png",
        width: 1200,
        height: 630,
        alt: "OrizzonSearch Business â€“ Find Businesses Near You",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: "OrizzonSearch Business | Business Directory - Find Businesses Near You",
    description: "Online business directory. Find businesses near you and list your business.",
    images: ["/og-image.png"],
  },
  robots: {
    index: true,
    follow: true,
    googleBot: {
      index: true,
      follow: true,
      "max-image-preview": "large",
      "max-snippet": -1,
      "max-video-preview": -1,
    },
  },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
  themeColor: "#0b1f3a",
};

import { CardNavigation } from "@/components/business/card-navigation";
export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={inter.variable}>
      <body className="font-sans">
        <CardNavigation />
        <ToastProvider>
          <div className="flex min-h-dvh flex-col pb-[calc(4rem+env(safe-area-inset-bottom))] lg:pb-0">
            <SiteHeader />
            <main className="flex-1">{children}</main>
            <SiteFooter />
          </div>
          <MobileBottomNav />
        </ToastProvider>
        <script src="/shuffle.js" defer />
      </body>
    </html>
  );
}
