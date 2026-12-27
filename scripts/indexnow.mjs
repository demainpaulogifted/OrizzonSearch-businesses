// Ping IndexNow (Bing, Yandex, Seznam, Naver) with every URL in the live sitemap.
// Run after deploy:  npm run indexnow
const SITE = "https://orizzonsearch.com";
const KEY = "39963b6bd735f46cd45f36f6ec14ea8b";
const xml = await (await fetch(SITE + "/sitemap.xml", { headers: { "User-Agent": "OrizzonSearch-IndexNow" } })).text();
const urlList = [...xml.matchAll(/<loc>([^<]+)<\/loc>/g)].map((m) => m[1]).filter((u) => u.startsWith(SITE));
if (!urlList.length) { console.error("No URLs found in sitemap"); process.exit(1); }
const res = await fetch("https://api.indexnow.org/indexnow", {
  method: "POST",
  headers: { "Content-Type": "application/json; charset=utf-8" },
  body: JSON.stringify({ host: "orizzonsearch.com", key: KEY, keyLocation: SITE + "/" + KEY + ".txt", urlList }),
});
console.log("IndexNow status:", res.status, "| URLs submitted:", urlList.length);