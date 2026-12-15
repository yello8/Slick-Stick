
-- SLICK STICK
-- Migration: 0002
-- Row Level Security and permission policies

-- 1. SECURITY HELPER FUNCTIONS

create or replace function public.is_venue_manager(p_venue_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select exists (
        select 1
        from public.venues v
        where v.id = p_venue_id
        and (
            v.created_by = (select auth.uid())
            or exists (
                select 1
                from public.venue_memberships vm
                where vm.venue_id = v.id
                and vm.profile_id = (select auth.uid())
                and vm.role in ('owner', 'director')
            )
        )
    );
$$;

create or replace function public.is_tournament_manager(p_tournament_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select exists (
        select 1
        from public.tournaments t
        where t.id = p_tournament_id
        and public.is_venue_manager(t.venue_id)
    );
$$;

create or replace function public.can_view_tournament(p_tournament_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select exists (
        select 1
        from public.tournaments t
        where t.id = p_tournament_id
        and (
            t.status <> 'draft'
            or public.is_tournament_manager(t.id)
        )
    );
$$;

-- 2. FUNCTION PERMISSIONS

revoke all on function public.is_venue_manager(uuid) from public;
revoke all on function public.is_tournament_manager(uuid) from public;
revoke all on function public.can_view_tournament(uuid) from public;

grant execute on function public.is_venue_manager(uuid) to authenticated;
grant execute on function public.is_tournament_manager(uuid) to authenticated;
grant execute on function public.can_view_tournament(uuid) to authenticated;

-- 3. ENABLE ROW LEVEL SECURITY

alter table public.profiles enable row level security;
alter table public.venues enable row level security;
alter table public.venue_memberships enable row level security;
alter table public.tournaments enable row level security;
alter table public.teams enable row level security;
alter table public.team_members enable row level security;
alter table public.tournament_entries enable row level security;
alter table public.matches enable row level security;
alter table public.match_participants enable row level security;
alter table public.payments enable row level security;

-- 4. PROFILES

create policy "Players read own profile"
on public.profiles for select
to authenticated
using (id = (select auth.uid()));

create policy "Players create own profile"
on public.profiles for insert
to authenticated
with check (id = (select auth.uid()));

create policy "Players update own profile"
on public.profiles for update
to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

-- 5. VENUES

create policy "Authenticated users view venues"
on public.venues for select
to authenticated
using (true);

create policy "Users create venues"
on public.venues for insert
to authenticated
with check (created_by = (select auth.uid()));

create policy "Venue managers update venues"
on public.venues for update
to authenticated
using (public.is_venue_manager(id))
with check (public.is_venue_manager(id));

create policy "Venue owners delete venues"
on public.venues for delete
to authenticated
using (
    created_by = (select auth.uid())
    or exists (
        select 1
        from public.venue_memberships vm
        where vm.venue_id = id
        and vm.profile_id = (select auth.uid())
        and vm.role = 'owner'
    )
);

-- 6. VENUE MEMBERSHIPS
-- Membership creation and role changes are server-controlled.

create policy "Members view own memberships"
on public.venue_memberships for select
to authenticated
using (
    profile_id = (select auth.uid())
    or public.is_venue_manager(venue_id)
);

-- 7. TOURNAMENTS

create policy "Users view published tournaments"
on public.tournaments for select
to authenticated
using (public.can_view_tournament(id));

create policy "Venue managers create tournaments"
on public.tournaments for insert
to authenticated
with check (
    created_by = (select auth.uid())
    and public.is_venue_manager(venue_id)
);

create policy "Tournament managers update tournaments"
on public.tournaments for update
to authenticated
using (public.is_tournament_manager(id))
with check (public.is_tournament_manager(id));

create policy "Tournament managers delete tournaments"
on public.tournaments for delete
to authenticated
using (
    public.is_tournament_manager(id)
    and status = 'draft'
);

-- 8. TEAMS

create policy "Users view tournament teams"
on public.teams for select
to authenticated
using (public.can_view_tournament(tournament_id));

create policy "Players create own teams"
on public.teams for insert
to authenticated
with check (
    captain_id = (select auth.uid())
    and exists (
        select 1
        from public.tournaments t
        where t.id = tournament_id
        and t.format = 'teams'
        and t.status = 'open'
    )
);

create policy "Captains and directors update teams"
on public.teams for update
to authenticated
using (
    captain_id = (select auth.uid())
    or public.is_tournament_manager(tournament_id)
)
with check (
    captain_id = (select auth.uid())
    or public.is_tournament_manager(tournament_id)
);

create policy "Captains and directors delete teams"
on public.teams for delete
to authenticated
using (
    captain_id = (select auth.uid())
    or public.is_tournament_manager(tournament_id)
);

-- 9. TEAM MEMBERS

create policy "Users view team memberships"
on public.team_members for select
to authenticated
using (
    profile_id = (select auth.uid())
    or exists (
        select 1
        from public.teams t
        where t.id = team_id
        and public.can_view_tournament(t.tournament_id)
    )
);

create policy "Players join open tournament teams"
on public.team_members for insert
to authenticated
with check (
    profile_id = (select auth.uid())
    and exists (
        select 1
        from public.teams tm
        join public.tournaments tr
          on tr.id = tm.tournament_id
        where tm.id = team_id
        and tr.status = 'open'
        and tr.format = 'teams'
    )
);

create policy "Players leave teams"
on public.team_members for delete
to authenticated
using (
    profile_id = (select auth.uid())
    or exists (
        select 1
        from public.teams t
        where t.id = team_id
        and public.is_tournament_manager(t.tournament_id)
    )
);

-- 10. TOURNAMENT ENTRIES

create policy "Players and directors view entries"
on public.tournament_entries for select
to authenticated
using (
    player_id = (select auth.uid())
    or public.is_tournament_manager(tournament_id)
);

create policy "Players register for singles"
on public.tournament_entries for insert
to authenticated
with check (
    player_id = (select auth.uid())
    and team_id is null
    and status = 'pending'
    and exists (
        select 1
        from public.tournaments t
        where t.id = tournament_id
        and t.format = 'singles'
        and t.status = 'open'
    )
);

create policy "Team captains register teams"
on public.tournament_entries for insert
to authenticated
with check (
    player_id is null
    and status = 'pending'
    and exists (
        select 1
        from public.teams tm
        join public.tournaments tr
          on tr.id = tm.tournament_id
        where tm.id = team_id
        and tm.tournament_id = tournament_id
        and tm.captain_id = (select auth.uid())
        and tr.format = 'teams'
        and tr.status = 'open'
    )
);

create policy "Tournament managers update entries"
on public.tournament_entries for update
to authenticated
using (public.is_tournament_manager(tournament_id))
with check (public.is_tournament_manager(tournament_id));

-- 11. MATCHES

create policy "Users view published matches"
on public.matches for select
to authenticated
using (public.can_view_tournament(tournament_id));

create policy "Tournament managers create matches"
on public.matches for insert
to authenticated
with check (public.is_tournament_manager(tournament_id));

create policy "Tournament managers update matches"
on public.matches for update
to authenticated
using (public.is_tournament_manager(tournament_id))
with check (public.is_tournament_manager(tournament_id));

create policy "Tournament managers delete matches"
on public.matches for delete
to authenticated
using (public.is_tournament_manager(tournament_id));

-- 12. MATCH PARTICIPANTS

create policy "Users view match participants"
on public.match_participants for select
to authenticated
using (
    exists (
        select 1
        from public.matches m
        where m.id = match_id
        and public.can_view_tournament(m.tournament_id)
    )
);

create policy "Tournament managers create participants"
on public.match_participants for insert
to authenticated
with check (
    exists (
        select 1
        from public.matches m
        where m.id = match_id
        and public.is_tournament_manager(m.tournament_id)
    )
);

create policy "Tournament managers update participants"
on public.match_participants for update
to authenticated
using (
    exists (
        select 1
        from public.matches m
        where m.id = match_id
        and public.is_tournament_manager(m.tournament_id)
    )
)
with check (
    exists (
        select 1
        from public.matches m
        where m.id = match_id
        and public.is_tournament_manager(m.tournament_id)
    )
);

create policy "Tournament managers delete participants"
on public.match_participants for delete
to authenticated
using (
    exists (
        select 1
        from public.matches m
        where m.id = match_id
        and public.is_tournament_manager(m.tournament_id)
    )
);

-- 13. PAYMENTS
-- Clients can read authorized payment records.
-- All payment writes must go through trusted backend services.

create policy "Payers and directors view payments"
on public.payments for select
to authenticated
using (
    payer_id = (select auth.uid())
    or exists (
        select 1
        from public.tournament_entries e
        where e.id = entry_id
        and public.is_tournament_manager(e.tournament_id)
    )
);

-- No client-side payment INSERT, UPDATE, or DELETE policies.
-- Supabase service role handles trusted payment operations.

-- END MIGRATION 0002
