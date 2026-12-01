-- Store recurring annual reminder as calendar month/day only (no year).
alter table public.memories
  add column if not exists annual_reminder_month smallint,
  add column if not exists annual_reminder_day smallint;

do $$
begin
  if not exists (select 1 from pg_constraint where conrelid = 'public.memories'::regclass and conname = 'memories_annual_reminder_month_range') then
    alter table public.memories add constraint memories_annual_reminder_month_range
      check (annual_reminder_month is null or annual_reminder_month between 1 and 12);
  end if;
  if not exists (select 1 from pg_constraint where conrelid = 'public.memories'::regclass and conname = 'memories_annual_reminder_day_range') then
    alter table public.memories add constraint memories_annual_reminder_day_range
      check (annual_reminder_day is null or annual_reminder_day between 1 and 31);
  end if;
  if not exists (select 1 from pg_constraint where conrelid = 'public.memories'::regclass and conname = 'memories_annual_reminder_pair') then
    alter table public.memories add constraint memories_annual_reminder_pair
      check ((annual_reminder_month is null and annual_reminder_day is null) or (annual_reminder_month is not null and annual_reminder_day is not null));
  end if;
end $$;


-- Keep annual reminders aligned with each account's local calendar.
alter table public.memories
  add column if not exists annual_reminder_timezone text not null default 'UTC';

-- Existing memories keep their former anniversary behavior.
update public.memories
set annual_reminder_month = extract(month from memory_date)::smallint,
    annual_reminder_day = extract(day from memory_date)::smallint
where annual_reminder_month is null and annual_reminder_day is null;

create unique index if not exists notifications_memory_anniversary_unique
  on public.notifications (memory_id, type)
  where memory_id is not null and type like 'memory_anniversary_%';

select cron.unschedule(jobid)
from cron.job
where jobname = 'everstar-annual-memory-reminders';

select cron.schedule(
  'everstar-annual-memory-reminders',
  '5 0 * * *',
  $job$
    insert into public.notifications (user_id, memory_id, type, title, body)
    select
      m.user_id,
      m.id,
      'memory_anniversary_' || extract(year from (now() at time zone m.annual_reminder_timezone))::integer::text,
      'A memory anniversary has returned',
      'A memory you chose to remember on this day is waiting for you.'
    from public.memories m
    where m.annual_reminder_month = extract(month from (now() at time zone m.annual_reminder_timezone))::integer
      and m.annual_reminder_day = extract(day from (now() at time zone m.annual_reminder_timezone))::integer
    on conflict (memory_id, type)
      where memory_id is not null and type like 'memory_anniversary_%'
    do nothing;
  $job$
);
