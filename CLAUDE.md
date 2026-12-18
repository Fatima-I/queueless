# NoLine (repo: Queueless)

Zero-hardware, browser-based real-time queue management micro-app, built for a competition with a hard deadline.

**Source of truth: `docs/SPEC.md`**, with one deliberate exception, secret handling. `admin_secret` lives in `queue_secrets` and visitor names live in `ticket_names`, never in the publicly readable `queues` or `tickets` tables. Realtime streams every row a client can SELECT, so anything in a public table is public. Both tables have RLS enabled and no policies, so only `security definer` functions can read them.

## Stack
Vite + React 19 + TypeScript, Tailwind CSS v4 (`@tailwindcss/vite`, tokens in `src/index.css` `@theme`), Supabase (Postgres, RLS, RPC, Realtime, Auth), react-router-dom, qrcode.react, lucide-react, Inter Variable. Lint: ESLint (`eslint.config.js`).

## Layout
- `src/config/presets.ts`: `APP_NAME` (rename the brand here only) and the 5 queue presets
- `src/lib/`: `supabase.ts` client, `types.ts`, `queueLogic.ts` (pure rules from spec §6), `localSession.ts`, `format.ts`
- `src/hooks/useAuth.tsx`: `AuthProvider` and `useAuth`
- `src/components/`, `src/pages/` (one file per route: Landing, Login, Dashboard, Demo, Create, Visitor, Staff, Display, NotFound)
- `supabase/migrations/`: run `001_schema.sql`, then `002_seed_demo.sql`, in the Supabase SQL Editor. `reset_demo()` is the single source of truth for demo data.

## Routes
`/` · `/login` · `/dashboard` (protected) · `/demo` · `/create` · `/q/:slug` (visitor) · `/q/:slug/staff` · `/q/:slug/display` (TV) · `*` (404)

## Rules
- Complete, production-ready code: no TODOs, placeholder logic or "implement later" bodies. The only exception is page stubs, which must be marked `// STUB`.
- Keep it simple: no extra libraries, no state-management library, no abstractions the spec does not need.
- If something is ambiguous or conflicts with the spec, ask before guessing.
- After changes, run `npm run build` and `npm run lint` and fix every error and warning in one pass.
- Anon users never write tables directly. All anon writes go through `security definer` RPCs that check permission (`can_manage_queue`).
