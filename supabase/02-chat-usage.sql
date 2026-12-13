create table if not exists chat_usage (
  id bigserial primary key,
  ip_hash text not null,
  created_at timestamptz not null default now()
);

create index if not exists chat_usage_ip_time on chat_usage (ip_hash, created_at);
create index if not exists chat_usage_time on chat_usage (created_at);

alter table chat_usage enable row level security;

grant all on table public.chat_usage to service_role;
grant usage, select on sequence public.chat_usage_id_seq to service_role;
