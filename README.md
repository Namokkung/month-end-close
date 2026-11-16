# Month-End Close Tracker

Static web app (GitHub Pages) + Supabase (Postgres, Auth, Realtime) for tracking monthly closing tasks per department, company and KPI.

## Setup

1. **Supabase**: create a project → SQL Editor → run `supabase/schema.sql`.
2. Authentication → Providers → Email: keep enabled, turn **off** "Confirm email".
3. Authentication → Users → **Add user** for the first admin: email `hofacaa01@fa-close.local`, a strong password, *Auto Confirm User* on.
4. SQL Editor:
   ```sql
   insert into public.profiles (id, username, role)
   select id, 'hofacaa01', 'admin' from auth.users where email = 'hofacaa01@fa-close.local';
   ```
5. Load your departments, companies and KPIs (seed SQL kept outside this repo).
6. Edit `config.js` with the project URL and **anon** key (Project Settings → API).
7. GitHub → Settings → Pages → Deploy from branch `main` / root.

Further users are created by an admin inside the app (Settings → Users).

## Security model

- All tables use row-level security; only users with an active row in `profiles` can read data.
- Settings, period locks and users: role `admin` only.
- Status records: `admin`, or `user` for their departments, and only while the period is not locked.
- The anon key in `config.js` is public by design; never commit the `service_role` key.
