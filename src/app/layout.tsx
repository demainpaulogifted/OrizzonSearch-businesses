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
    default: "OrizzonSearch Business | Discover Local Businesses Worldwide",
    template: "%s | OrizzonSearch Business",
  },
  description:
    "Discover businesses near you and worldwide. Find local services, shops, restaurants and professionals by city, state or country. Explore business profiles, reviews and contact details, or list your business to get discovered online.",
  applicationName: "OrizzonSearch Business",
  alternates: { canonical: "/" },
  openGraph: {
    type: "website",
    siteName: "OrizzonSearch Business",
    url: siteUrl,
    title: "OrizzonSearch Business | Discover Local Businesses Worldwide",
    description: "Find businesses near you or anywhere in the world. Search local services, explore trusted business profiles and get discovered by customers.",
  },
  twitter: {
    card: "summary_large_image",
    title: "OrizzonSearch Business | Discover Local Businesses Worldwide",
    description: "Find businesses near you or anywhere in the world.",
  },
  robots: { index: true, follow: true, googleBot: { index: true, follow: true, "max-image-preview": "large", "max-snippet": -1, "max-video-preview": -1 } },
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
      <script src="/shuffle.js" defer />
    </body>
    </html>
  );
}
