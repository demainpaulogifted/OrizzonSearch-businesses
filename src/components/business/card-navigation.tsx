"use client";
import { useEffect } from "react";
import { useRouter } from "next/navigation";

const VB = /view\s+business/i;

function interactive(el: Element | null): boolean {
  while (el) {
    const t = el.tagName;
    if (t === "A" || t === "BUTTON" || t === "INPUT" || t === "SELECT" || t === "TEXTAREA") return true;
    if (el.getAttribute("role") === "button" || el.getAttribute("contenteditable")) return true;
    el = el.parentElement;
  }
  return false;
}

function cardRoot(a: HTMLAnchorElement): HTMLElement | null {
  let el: HTMLElement | null = a.parentElement;
  while (el && el !== document.body) {
    if (el.querySelector("img")) return el;
    el = el.parentElement;
  }
  return null;
}

export function CardNavigation() {
  const router = useRouter();
  useEffect(() => {
    const seen = new WeakSet<HTMLElement>();
    const hrefs = new WeakMap<HTMLElement, string>();
    let raf = 0;
    const tag = () => {
      for (const a of Array.from(document.querySelectorAll("a"))) {
        const txt = (a.textContent || "").trim();
        if (!VB.test(txt)) continue;
        a.setAttribute("data-oz-vb", "1");
        const href = a.getAttribute("href") || "";
        if (!href || href.startsWith("#")) continue;
        const card = cardRoot(a);
        if (!card || seen.has(card)) continue;
        seen.add(card);
        hrefs.set(card, href);
        card.setAttribute("data-oz-card", "1");
        card.setAttribute("tabindex", "0");
        const h = card.querySelector("h3,h2");
        card.setAttribute("aria-label", "Open " + ((h && h.textContent) || "business") + " profile");
        try { router.prefetch(href); } catch {}
      }
    };
    const schedule = () => {
      if (raf) return;
      raf = requestAnimationFrame(() => { raf = 0; tag(); });
    };
    tag();
    const mo = new MutationObserver(schedule);
    mo.observe(document.body, { childList: true, subtree: true });
    const click = (e: MouseEvent) => {
      const t = e.target as Element | null;
      if (!t || !t.closest) return;
      const card = t.closest("[data-oz-card]") as HTMLElement | null;
      if (!card || interactive(t)) return;
      if (window.getSelection && String(window.getSelection())) return;
      const href = hrefs.get(card);
      if (!href) return;
      e.preventDefault();
      router.push(href);
    };
    const key = (e: KeyboardEvent) => {
      if (e.key !== "Enter" && e.key !== " ") return;
      const t = e.target as Element | null;
      const card = t && t.closest ? (t.closest("[data-oz-card]") as HTMLElement | null) : null;
      if (!card || e.target !== card) return;
      const href = hrefs.get(card);
      if (!href) return;
      e.preventDefault();
      router.push(href);
    };
    const over = (e: PointerEvent) => {
      const t = e.target as Element | null;
      const card = t && t.closest ? (t.closest("[data-oz-card]") as HTMLElement | null) : null;
      if (!card) return;
      const href = hrefs.get(card);
      if (href) { try { router.prefetch(href); } catch {} }
    };
    document.addEventListener("click", click);
    document.addEventListener("keydown", key);
    document.addEventListener("pointerover", over);
    return () => {
      mo.disconnect();
      if (raf) cancelAnimationFrame(raf);
      document.removeEventListener("click", click);
      document.removeEventListener("keydown", key);
      document.removeEventListener("pointerover", over);
    };
  }, [router]);
  return null;
}
