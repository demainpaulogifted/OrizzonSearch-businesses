# OrizzonSearch Business

ONE unified application: public discovery, customer accounts, business-owner
workspace and administration. One Next.js codebase, one Supabase project,
one PostgreSQL database, one auth system, one deployment.

## Stack
Next.js 16 (App Router, proxy.ts) - TypeScript - Tailwind CSS v4 -
Supabase (PostgreSQL + Auth + Storage, @supabase/ssr) - Vercel-compatible.

## Setup
1. npm install
2. node scripts/scaffold-placeholders.mjs
3. Copy .env.example to .env.local and fill in Supabase values (never commit it).
4. Apply supabase/migrations/* in order (Supabase SQL Editor, or supabase db push).
5. Supabase Dashboard > Auth: Site URL http://localhost:3000,
   Redirect URLs http://localhost:3000/** , enable Google provider.
6. npm run dev

## Phases
1. Foundation, auth, UI (this commit)
2. Business profiles + discovery engine
3. Plans, verification, subscriptions, events
4. Advertising + payments
5. Admin, security, production readiness

Admin allowlist is server-only via ADMIN_EMAILS. Every /admin page and every
future admin action is authorized on the server (src/lib/auth/guards.ts).