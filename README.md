# Manpower Tracker SG

Attendance, project P&L, phone clock-in and client invoices for a Singapore manpower supply company.
Live: https://youneecorn.github.io/manpower-tracker/ (open `index.html` locally to try it). With `config.js` left blank it runs in **demo mode** (data stays in that browser).

## Go live (shared data + logins), about 10 minutes
1. Create a free project at supabase.com.
2. SQL Editor: paste `schema.sql` and run it. Then run: `insert into admins values ('you@yourcompany.sg');`
3. Authentication > Providers > Email: turn **off** "Confirm email" (or confirm users yourself).
4. Authentication > Users > Add user: create your own login, and one for each worker (same email as in the Workers tab).
5. Project Settings > API: copy the Project URL and anon key into `config.js`.
6. Host the folder (GitHub Pages, Netlify, etc.). It must be served over **https** for phone GPS to work.

## Roles
- **Admin** (email in `admins`): dashboard, attendance, projects, workers, invoices, settings.
- **Worker** (email in `workers`): phone screen with a big Clock in / Clock out button. Time comes from the server, and GPS is recorded and checked against the site's radius.

## Pay rules (Employment Act Part IV, simplified)
Normal hours 8/day (9 on a 5-day week, set in Settings), 44/week. OT is 1.5×. Rest-day and public-holiday hours use one multiplier (2×).
Shows warnings for days over 12 hrs and for more than 72 OT hrs/month. The break is deducted only on shifts over 6 hrs.
Check the public holiday list and rest-day rules against MOM before running payroll.
