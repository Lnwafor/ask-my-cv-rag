# Ask my CV, RAG agent

An AI chat on my portfolio website that answers questions about my experience from my CV and project write-ups. When the answer is not in the documents, it says so and points the visitor to the contact form instead of guessing.

Try it live in the "Ask questions about my experience" section of the portfolio website.

## Demo

[Watch the 37-second demo on Loom](https://www.loom.com/share/45da1d04785e4486b7f741e2fd6a417a)

The demo shows grounded answers about projects and tools, an answer in German for a question asked in German, and the fallback to the contact form for a question the documents don't cover.

## How it works

```mermaid
flowchart LR
    subgraph Ingestion [Ingestion, n8n]
        A[Knowledge base<br>Markdown files] --> B[Load and split<br>into chunks]
        B --> C[Gemini embeddings]
        C --> D[(Supabase<br>pgvector)]
    end
    subgraph Chat [Chat, Supabase Edge Function]
        E[Website chat] --> F[Origin check<br>and rate limit]
        F --> G[Embed question]
        G --> H[Find 4 closest chunks]
        D --> H
        H --> I[Gemini answers<br>from the chunks only]
        I --> E
    end
```

1. **Ingestion.** An n8n workflow reads the Markdown files in `knowledge-base/` (my real CV files are not published, the folder holds a fictional example), splits them into chunks, tags each chunk with its source file, creates embeddings with Gemini and stores them in a Supabase table with pgvector.
2. **Retrieval.** For each question, the Edge Function embeds the question and calls `match_documents` to find the 4 most similar chunks.
3. **Answer.** Gemini receives the chunks and a short set of rules, and answers only from that context. Anything outside the context gets the fallback answer with the contact form.

## Guardrails

- **Grounded answers only.** The model answers from the retrieved chunks. Questions about salary, contact details or anything not in the documents get a fixed fallback answer.
- **No keys in the browser.** The website only calls the Edge Function. The Gemini key and the Supabase service key live in Supabase secrets.
- **Origin check.** The function only accepts requests from the website's own addresses.
- **Rate limits.** 10 questions per visitor per hour and 200 per day in total, so the free tiers cannot be drained.
- **Privacy.** Visitor IP addresses are never stored. The function keeps only a salted SHA-256 hash for rate limiting.
- **Input limit.** Questions are capped at 500 characters.
- **Locked-down database.** Row Level Security is on for both tables, and only the service role can read or write them.

## Files

| File | Purpose |
|---|---|
| `knowledge-base/example-profile.md` | a fictional example of the file format. The real knowledge base stays private |
| `supabase/01-setup-vector-store.sql` | `documents` table, `match_documents` search function, access rules |
| `supabase/02-chat-usage.sql` | `chat_usage` table for rate limiting |
| `supabase/functions/ask-my-cv/index.ts` | the Edge Function: checks, retrieval and answer |
| `n8n/ingestion-workflow.json` | exported n8n workflow that loads the knowledge base into Supabase |

## Setup

### 1. Supabase
1. Create a free project.
2. In SQL Editor, run `supabase/01-setup-vector-store.sql`, then `supabase/02-chat-usage.sql`.

### 2. Ingestion with n8n
1. Put your own Markdown files in `knowledge-base/`, one topic per file (profile, experience, projects, skills, rules for the assistant). Use `example-profile.md` as a guide.
2. Run n8n in Docker with the knowledge base mounted at `/files`:
   ```
   docker run -it --rm --name n8n -p 5678:5678 -v n8n_data:/home/node/.n8n -v <path-to>/knowledge-base:/files -e N8N_RESTRICT_FILE_ACCESS_TO=/files docker.n8n.io/n8nio/n8n
   ```
3. Import `n8n/ingestion-workflow.json` (Workflows → Import from file).
4. Add two credentials and select them in the nodes: Supabase API (Project URL and secret key) and Google Gemini (PaLM) API.
5. Click Execute workflow. The flow is: Manual trigger → Read Files from Disk (`/files/*.md`) → Supabase Vector Store (insert into `documents`), with a Default Data Loader that adds the file name as `source` metadata and Gemini embeddings.
6. To update the knowledge base later, empty the table first (`truncate documents;` in SQL Editor), then run the workflow again, so no chunk is stored twice.

### 3. Edge Function
1. Create a function named `ask-my-cv` and paste `supabase/functions/ask-my-cv/index.ts`.
2. Turn off "Verify JWT", since the website calls the function without a Supabase session.
3. Add these secrets:

| Secret | Value |
|---|---|
| `GEMINI_API_KEY` | API key from Google AI Studio |
| `GEMINI_MODEL` | chat model, for example `gemini-3.5-flash-lite` |
| `ALLOWED_ORIGINS` | website addresses, comma-separated |
| `IP_HASH_SALT` | a long random string |

### 4. Website
The website sends `POST` requests with `{"question": "..."}` to the function URL and shows the `answer` field from the response.

## Tools used

n8n, Google Gemini API (embeddings and chat), Supabase (Postgres, pgvector, Edge Functions on Deno), Lovable for the website. Cost: €0 per month on free tiers.

## Author

L. Nwafor – AI & Business Automation Specialist · [GitHub](https://github.com/Lnwafor)
