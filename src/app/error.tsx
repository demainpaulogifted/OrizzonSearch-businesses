"use client";

import { useEffect } from "react";
import { Button, Card } from "@/components/ui";

export default function Error({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  useEffect(() => {
    console.error(error);
  }, [error]);
  return (
    <div className="mx-auto max-w-xl px-4 py-16">
      <Card className="p-8 text-center">
        <h1 className="text-xl font-extrabold text-navy-900">Something went wrong</h1>
        <p className="mt-2 text-sm text-navy-600">An unexpected error occurred. If this keeps happening, contact support.</p>
        <Button className="mt-6" onClick={reset}>Try again</Button>
      </Card>
    </div>
  );
}