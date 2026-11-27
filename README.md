# OSCA Bauan Record Management System

A web-based administrative portal for the Office for Senior Citizens Affairs (OSCA), Municipality of Bauan, Batangas. It is the staff-facing companion to the OSCA Senior Citizen ID Application System and supports application processing, records management, and Senior Citizen ID issuance.

## Overview
The portal provides role-based workspaces for authorized OSCA personnel. It supports the review of submitted applications, management of applicant records, status updates, ID Maker queue operations, and administrative oversight.

## User Portals
- **Admin Portal** — administrative access and system oversight.
- **Staff Portal** — applicant record management, application review, document checking, status processing, and operational reporting.
- **ID Maker Portal** — ID production queue and release-related workflows.

Access is controlled through authenticated accounts and role-based permissions.

## Main Features

### Application and applicant records
- View and manage submitted applicant records.
- Review application details and supporting documents.
- Process application statuses: Pending, Under Review, In Process, Ready for Release, Completed, and Rejected.
- Record ID release/pickup details, including who claimed the ID.
- Manage applicant remarks and record updates.
- Support application replacement workflows.

### ID issuance
- ID Maker queue for applications ready for ID production.
- Queue status and release workflow.
- ID issuance monitoring and related analytics.

### Analytics and AI-assisted insights
- Dashboard metrics and operational summaries.
- AI-generated analytics insights for staff and ID Maker operations.
- Configurable provider fallback support for Groq, OpenRouter, and Cloudflare Workers AI, depending on available credentials and provider limits.
- AI-generated insights are intended to support staff interpretation and decision-making, not replace official OSCA records or staff judgment.

### Administration and accountability
- Role-based authentication.
- Audit logs for system and record activities.
- Backup and recovery tools.
- System settings and administrative controls.
- SMS integration for applicant notifications when configured.

## Technology
- **Frontend:** HTML, CSS, JavaScript
- **Backend:** Node.js, Express
- **Database and file storage:** Supabase
- **Authentication:** bcrypt and JSON Web Tokens
- **Email/SMS integrations:** Nodemailer, Resend, and configured SMS provider integrations
- **AI analytics providers:** Groq, OpenRouter, and Cloudflare Workers AI (configured through server-side environment variables)

## Repository Structure
| Path | Purpose |
|---|---|
| login.html | Staff portal login |
| admin.html | Admin workspace |
| staff.html | Staff workspace |
| idmaker.html | ID Maker workspace |
| app.js | Shared frontend behavior |
| admin.js | Admin portal behavior |
| staff.js | Staff portal behavior |
| idmaker.js | ID Maker portal behavior |
| base.css | Shared styles |
| admin.css, staff.css, idmaker.css | Portal-specific styles |
| backend/server.js | Express API entry point |
| backend/routes/ | API route definitions |
| backend/controllers/ | Application, audit, backup, queue, and analytics controllers |
| backend/config/ | Supabase and AI provider configuration |
| backend/migrations/ | Database migration files |
| backend/tests/ | Automated backend tests |
| local-server.js | Local static frontend server |
| package.json | Project scripts and dependencies |

## Requirements
- Node.js 22.x
- npm
- A configured Supabase project with the required tables, storage buckets, and access policies
- Server-side environment variables for Supabase and any enabled integrations

## Local Setup
1. Clone the repository and open a terminal in the project root.
2. Install dependencies:

       npm install

3. Create a private root-level .env file and configure the Supabase URL and server-side key required by the backend:

       SUPABASE_URL=your_supabase_project_url
       SUPABASE_SECRET_KEY=your_supabase_secret_key
       PORT=5000

4. Add credentials for optional integrations only when enabled. AI analytics provider configuration uses server-side environment variables such as GROQ_API_KEY, OPENROUTER_API_KEY, and CLOUDFLARE_API_TOKEN with CLOUDFLARE_ACCOUNT_ID. Keep all credentials private.
5. Start the API in one terminal:

       node backend/server.js

6. Start the frontend static server in another terminal:

       node local-server.js --port=5500

7. Open http://localhost:5500/login.html.

The frontend is configured for the local API on port 5000 during local development. Login and application data require valid Supabase credentials, database tables, policies, and authorized user records. No default or seed login credentials are included.

## Tests
Run the backend test suite with:

       npm test

## Deployment
The project supports deployment of the frontend and Express API through the configured hosting setup. Set environment variables in the hosting provider rather than committing them to the repository. Ensure the frontend API base URL, CORS origins, Supabase policies, and storage configuration match the deployed environment.

## Security and Privacy
- Never commit .env files, API keys, service-role keys, access tokens, or real applicant records.
- Keep privileged Supabase credentials on the server only.
- Restrict portal access to authorized OSCA personnel.
- Apply appropriate access policies to applicant records and uploaded documents.
- Treat AI-generated insights as decision-support content and verify important findings against the underlying records.
- Handle personal information in accordance with applicable privacy requirements, including the Philippine Data Privacy Act.

## Companion Application
The public-facing applicant portal is maintained separately in the [OSCA Bauan Senior Citizen ID Application System](https://github.com/faithmvalencia5/Application-System).
