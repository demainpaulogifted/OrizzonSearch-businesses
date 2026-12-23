import { Star } from "lucide-react";

export function RatingSummary({ average, total, counts }: { average: number; total: number; counts: Record<number, number> }) {
  if (!total) return null;
  return (
    <div className="mb-4 grid grid-cols-[auto_1fr] items-center gap-4 rounded-xl border border-line bg-white p-4">
      <div className="text-center">
        <p className="text-4xl font-extrabold tabular-nums text-navy-900">{average.toFixed(1)}</p>
        <div className="mt-1 flex justify-center">
          {Array.from({ length: 5 }).map((_, i) => (
            <Star key={i} className={"size-4 " + (i < Math.round(average) ? "fill-accent-400 text-accent-400" : "text-navy-100")} />
          ))}
        </div>
        <p className="mt-1 text-xs text-navy-500">{total} {total === 1 ? "review" : "reviews"}</p>
      </div>
      <div className="space-y-1">
        {[5, 4, 3, 2, 1].map((s) => {
          const n = counts[s] ?? 0;
          const pct = total ? Math.round((n / total) * 100) : 0;
          return (
            <div key={s} className="flex items-center gap-2 text-xs text-navy-600">
              <span className="w-3 tabular-nums">{s}</span>
              <Star className="size-3 fill-accent-400 text-accent-400" />
              <div className="h-1.5 flex-1 overflow-hidden rounded-full bg-soft">
                <div className="h-full rounded-full bg-primary-600" style={{ width: pct + "%" }} />
              </div>
              <span className="w-6 text-right tabular-nums">{n}</span>
            </div>
          );
        })}
      </div>
    </div>
  );
}