"use client";

import { createContext, useCallback, useContext, useMemo, useRef, useState, type ReactNode } from "react";
import { CheckCircle2, Info, X, XCircle } from "lucide-react";
import { cn } from "@/lib/utils";

type Tone = "success" | "error" | "info";
type Toast = { id: number; title: string; tone: Tone };

const ToastContext = createContext<{ push: (title: string, tone?: Tone) => void } | null>(null);

export function useToast() {
  const ctx = useContext(ToastContext);
  if (!ctx) throw new Error("useToast must be used inside <ToastProvider>");
  return ctx;
}

export function ToastProvider({ children }: { children: ReactNode }) {
  const [toasts, setToasts] = useState<Toast[]>([]);
  const idRef = useRef(0);

  const dismiss = useCallback((id: number) => {
    setToasts((t) => t.filter((x) => x.id !== id));
  }, []);

  const push = useCallback(
    (title: string, tone: Tone = "info") => {
      const id = ++idRef.current;
      setToasts((t) => [...t.slice(-3), { id, title, tone }]);
      setTimeout(() => dismiss(id), 4500);
    },
    [dismiss]
  );

  const value = useMemo(() => ({ push }), [push]);

  return (
    <ToastContext.Provider value={value}>
      {children}
      <div aria-live="polite" role="status" className="pointer-events-none fixed right-4 top-20 z-[100] flex w-[min(22rem,calc(100vw-2rem))] flex-col gap-2">
        {toasts.map((t) => (
          <div
            key={t.id}
            className={cn(
              "pointer-events-auto flex items-start gap-2 rounded-lg border bg-white p-3 shadow-lg",
              t.tone === "success" && "border-green-200",
              t.tone === "error" && "border-red-200",
              t.tone === "info" && "border-line"
            )}
          >
            {t.tone === "success" ? (
              <CheckCircle2 className="mt-0.5 size-4 shrink-0 text-green-600" />
            ) : t.tone === "error" ? (
              <XCircle className="mt-0.5 size-4 shrink-0 text-red-600" />
            ) : (
              <Info className="mt-0.5 size-4 shrink-0 text-brand-600" />
            )}
            <p className="flex-1 text-sm text-navy-900">{t.title}</p>
            <button onClick={() => dismiss(t.id)} aria-label="Dismiss notification" className="text-navy-600 hover:text-navy-900">
              <X className="size-4" />
            </button>
          </div>
        ))}
      </div>
    </ToastContext.Provider>
  );
}