import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  redirects: async () => [{ source: '/biz/:path*', destination: '/:path*', permanent: true }],
  images: {
    remotePatterns: [
      { protocol: "https", hostname: "**.supabase.co" },
      { protocol: "https", hostname: "images.unsplash.com" },
    ],
  },
};

export default nextConfig;