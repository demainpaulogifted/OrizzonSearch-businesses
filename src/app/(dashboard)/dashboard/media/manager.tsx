"use client";

import { useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { Button, Card } from "@/components/ui";
import { useToast } from "@/components/toast";

type Media = { id: string; public_url: string; category: string; title: string | null; caption: string | null; kind: string };

export function MediaManager({ businessId, businessName, initial }: {
  businessId: string; businessName: string; initial: Media[];
}) {
  const [items, setItems] = useState(initial);
  const [uploading, setUploading] = useState(false);
  const { push } = useToast();

  async function upload(files: FileList | null, category: string) {
    if (!files || files.length === 0) return;
    setUploading(true);
    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) { push("Not signed in", "error"); setUploading(false); return; }

    for (const f of Array.from(files)) {
      const path = `${user.id}/${businessId}/${Date.now()}_${f.name.replace(/[^a-zA-Z0-9._-]/g, "_")}`;
      const { error } = await supabase.storage.from("business-media").upload(path, f, { contentType: f.type, upsert: false });
      if (error) { push(error.message, "error"); continue; }
      const { data } = supabase.storage.from("business-media").getPublicUrl(path);
      const { data: row, error: rowErr } = await supabase
        .from("business_media")
        .insert({ business_id: businessId, storage_path: path, public_url: data.publicUrl, kind: "image", category, title: f.name })
        .select("*").single();
      if (!rowErr && row) setItems((it) => [...it, row as Media]);
    }
    setUploading(false);
    push("Uploaded", "success");
  }

  return (
    <div className="space-y-4">
      <Card className="p-5">
        <p className="text-sm font-bold text-navy-900">Upload photos to {businessName}</p>
        <p className="mt-1 text-xs text-navy-600">Next.js will serve WebP-optimized versions automatically.</p>
        <div className="mt-3 grid gap-3 md:grid-cols-3">
          {(["storefront","interior","menu","team","product","other"] as const).map((cat) => (
            <label key={cat} className="cursor-pointer rounded-lg border border-line bg-soft p-3 text-center hover:border-primary-600">
              <p className="text-xs font-semibold capitalize text-navy-700">{cat.replace("_"," ")}</p>
              <input
                type="file" accept="image/*" multiple hidden disabled={uploading}
                onChange={(e) => upload(e.target.files, cat)}
              />
              <p className="mt-1 text-[11px] text-navy-600">Click to choose files</p>
            </label>
          ))}
        </div>
      </Card>
      <Card className="p-5">
        <p className="mb-3 text-sm font-bold text-navy-900">Library ({items.length})</p>
        <div className="grid grid-cols-3 gap-2 md:grid-cols-6">
          {items.map((m) => (
            <div key={m.id} className="relative aspect-square overflow-hidden rounded-lg bg-soft">
              <img src={m.public_url} alt={m.title ?? ""} className="size-full object-cover" />
              <span className="absolute left-1 top-1 rounded bg-navy-950/60 px-1.5 py-0.5 text-[9px] font-bold uppercase text-white">{m.category}</span>
            </div>
          ))}
        </div>
      </Card>
    </div>
  );
}