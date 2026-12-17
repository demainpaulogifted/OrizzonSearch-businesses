"use client";

import Link from "next/link";
import { Card, Button } from "@/components/ui";

export function NearMeClient() {
  return (
    <main className="mx-auto max-w-3xl px-4 py-10">
      <h1 className="text-2xl font-extrabold text-navy-900">Businesses near me</h1>
      <p className="mt-2 text-sm text-navy-600">
        Find nearby businesses using your device location. Your browser will ask
        for permission only when you choose the Near Me option in search.
      </p>
      <Card className="mt-6 p-6 text-center">
        <p className="text-sm text-navy-600">
          Open business search and select Near me to share your location and
          find businesses with available coordinates.
        </p>
        <div className="mt-4">
          <Link href="/search">
            <Button>Open business search</Button>
          </Link>
        </div>
        <div className="mt-4 flex flex-wrap justify-center gap-3 text-sm">
          <Link href="/discover" className="font-semibold text-primary-700">Browse all locations</Link>
          <Link href="/locations" className="font-semibold text-primary-700">Browse cities</Link>
        </div>
      </Card>
    </main>
  );
}