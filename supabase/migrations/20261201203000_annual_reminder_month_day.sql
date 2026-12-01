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
