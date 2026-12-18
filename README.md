# NoLine

NoLine (repo: Queueless) is a zero-hardware, browser-based real-time queue manager. Visitors scan a QR code to join a queue on their own phone, staff call people from any browser, and a TV display shows who is being served. There is no app to install and no hardware to buy. Updates are pushed live through Supabase Realtime.

Stack: Vite, React, TypeScript, Tailwind CSS v4, Supabase, react-router-dom, qrcode.react and lucide-react.

## Local setup

Requires Node 20 or newer.

```bash
npm install
cp .env.example .env.local   # then fill in the two values (see below)
npm run dev                  # http://localhost:5173
```

### Environment variables (`.env.local`)

In the Supabase dashboard, open **Project Settings → API** and copy:

```
VITE_SUPABASE_URL=https://<your-project-ref>.supabase.co
VITE_SUPABASE_ANON_KEY=<the "anon" / publishable key>
```

`.env.local` is git-ignored. Never put the `service_role` key in this file: every `VITE_` variable ships to the browser.

Restart `npm run dev` after changing `.env.local`.

### Database

In the Supabase dashboard, open **SQL Editor → New query**. Paste and run each file in full, **in this order**:

1. `supabase/migrations/001_schema.sql`: tables, row-level security, functions and the Realtime publication.
2. `supabase/migrations/002_seed_demo.sql`: the demo queue at `/q/demo`.

Both files can be re-run safely. Re-running `001` **drops and recreates every NoLine table**, which deletes all queue data, so after re-running it, run `002` again.

## Scripts

| Command | What it does |
| --- | --- |
| `npm run dev` | Dev server on port 5173 (also reachable on the LAN and in Codespaces) |
| `npm run build` | Type-check and production build to `dist/` |
| `npm run lint` | ESLint |
| `npm run preview` | Serve the production build locally |

## Deploy to Vercel

1. Push the repo to GitHub and import it in Vercel (framework preset: **Vite**).
2. Under **Settings → Environment Variables**, add `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` with the same values as `.env.local`.
3. Deploy. `vercel.json` rewrites every route to `index.html`, so deep links like `/q/demo/display` work.
4. In Supabase, open **Authentication → URL Configuration** and set **Site URL** to your Vercel URL. Add it to **Redirect URLs** as well, so sign-in links return to the deployed app.
